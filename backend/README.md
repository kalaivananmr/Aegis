# Aegis Backend — Modules 1, 2 & 3 (PFM, Vault, Bill Reminders)

Implements the sync API described in [`../docs/12-api-specifications.md`](../docs/12-api-specifications.md) for:
- **Module 1 (PFM):** accounts, categories, transactions, budgets.
- **Module 2 (Vault):** document metadata sync + step-up-gated encrypted file storage.
- **Module 3 (Bill & Payment Reminders):** reminder sync + server-side due-date classification + push-token registration.

See [`../docs/10-database-schema.md`](../docs/10-database-schema.md) for the data model this mirrors.

## What this is (and isn't)

This is a **sync backend**, not a plain CRUD API — the Flutter app (see `../mobile`) is offline-first with local SQLite as its source of truth (per [`../docs/13-system-architecture.md`](../docs/13-system-architecture.md)); this service exists to durably back up and multi-device-sync that data. Sensitive fields (`amountEncrypted`, `nameEncrypted`, `extractedFieldsEncrypted`, the document file blob itself, etc.) arrive and leave as opaque ciphertext — **this service never decrypts anything**. Client-side encryption is the mobile app's responsibility.

`User.encryptionSalt` (added alongside the mobile app's crypto layer) is the one encryption-adjacent thing this service *does* own: a random salt generated once at signup and returned on every signup/login response. It has to be server-stored, not device-generated, so every device the user logs into derives the same AES key from the same password — otherwise a second device could never decrypt data the first device encrypted. It's non-secret salt material, not a key; storing it here doesn't weaken the zero-knowledge model (see `../mobile/README.md`'s crypto section and `prisma/schema.prisma`'s comment on the field).

## Module 1 — implementation notes / deliberate deviations from the top-level API spec

- **Per-entity sync cursors, not one global cursor.** Each entity table has its own Postgres auto-increment `sync_version` sequence rather than one shared sequence across tables. `GET /v1/sync/pull` takes `sinceAccounts`/`sinceCategories`/`sinceTransactions`/`sinceBudgets`/`sinceDocuments`/`sinceReminders` query params and returns a `cursor` object with the same shape. Simpler to implement correctly than a cross-table shared sequence; the client just persists whatever cursor object it's given.
- **`create` and `update` are both routed through one idempotent upsert path.** Since the client (offline-first) generates its own UUIDs, "create" and "update" are indistinguishable from the server's perspective — both are `id`-keyed upserts with last-write-wins conflict resolution by `clientUpdatedAt` vs the server row's stored `updatedAt`.
- **Every adapter's `upsert()` stores the client's `clientUpdatedAt` as the row's `updatedAt` — it does not let Prisma's `@updatedAt` auto-populate with server write time.** This was a real bug, found via the mobile app's Bills integration test, not a preemptive design choice: comparing a server-write-time value against a client-claimed value lets ordinary network latency alone flip a conflict-check outcome. Concretely, Bills' auto-match does a create-push then, moments later, an update-push for the same row; the *first* push's actual server-side write (delayed by its own network round trip) could land chronologically *after* the *second* push's client timestamp, causing the backend to reject the second (genuinely newer) write as `SERVER_NEWER`. Storing the client's own claimed timestamp keeps every future comparison apples-to-apples regardless of per-request latency. See `src/modules/sync/types.ts`'s `EntityAdapter.upsert` doc comment and `../mobile/README.md`'s "bugs this process caught" section for the full story.
- **Auth is self-rolled JWT + Argon2id, not AWS Cognito**, for now — Cognito requires a provisioned AWS User Pool, which needs real AWS account access (see the root README/roadmap note on AWS Free Tier setup being a separate follow-up step). This auth module is written to be swapped for Cognito later without touching the sync engine — only `middleware/authenticate.ts` and `modules/auth/*` would change.

## Module 2 (Vault) — how step-up auth actually works here

The API spec says step-up auth is issued "after a local biometric/PIN re-check" — but a server has no way to observe a client-side biometric prompt. A naive implementation (any valid access token can call `/auth/step-up` and get a token) would give **zero additional protection** over the access token alone, contradicting the spec's own claim that "Vault data access can't happen on a stolen/replayed session token alone." So this is implemented as real challenge/response public-key crypto, not a rubber-stamp endpoint:

1. **Device key registration** (`POST /v1/devices/me/vault-key`, one-time per device): the client generates an Ed25519 keypair in the OS Secure Enclave/Keystore — the private key is non-exportable and only usable after a real biometric/PIN unlock. Only the public key (SPKI DER, base64) is sent to the server.
2. **Challenge** (`POST /v1/auth/step-up/challenge`): server generates a random 32-byte nonce, stores it single-use with a 2-minute expiry, returns it.
3. **Verify** (`POST /v1/auth/step-up/verify`): client signs the nonce with the device's private key (which requires the biometric prompt to have just succeeded) and sends the signature. Server verifies it against the registered public key with `crypto.verify`, consumes the challenge, and only then issues a 5-minute step-up JWT (signed with a **separate secret** from the access-token secret — a leak of one doesn't grant the other).
4. `PUT/GET /v1/documents/:id/file` require a valid `X-Step-Up-Token` header whose `sub`/`deviceId` match the authenticated session — a stolen access token alone cannot retrieve or overwrite a document's file.

This is genuinely more backend work than the rest of the API, but it's the one place in Module 1+2 where "the docs promised a security property" and "what's actually enforced" would otherwise silently diverge — see [Security Architecture §3](../docs/14-security-architecture.md).

The E2E data-encryption key-wrapping story (multi-device access to the *content* encryption keys themselves, [Security Architecture §2.1](../docs/14-security-architecture.md)) is a **separate, still-unbuilt** piece of work — this device key only proves device presence for step-up auth, it does not wrap/unwrap the Master Key.

Document **metadata** (type, OCR-extracted fields, tags, blind-index search tokens, expiry date) syncs through the normal push/pull engine like any other entity (`src/modules/sync/entities/documents.ts`). The **file blob** is deliberately separate — too large for the sync batch model and has its own access-control requirement (FR-VAULT-07) that metadata sync doesn't.

## Module 3 (Bills) — why there's no server-side auto-match logic

FR-BILL-04 ("auto-match a transaction to a reminder") sounds like server business logic, but it isn't one here, and can't be: matching means comparing a reminder's title/amount against a transaction's counterparty/amount, and both are client-encrypted ciphertext the server never decrypts. So the match is computed **on-device**, where the decryption keys actually live, and the server just stores whatever `status`/`lastMatchedTransactionId` the client already determined — validated for ownership like any other cross-entity reference (`src/modules/sync/entities/reminders.ts`), but never computed here. This is a direct consequence of the on-device-first principle in [Security Architecture](../docs/14-security-architecture.md), not an oversight.

What *is* legitimately server-side: classifying a reminder as `overdue` / `due_today` / `upcoming`. `nextDueDate` is deliberately plaintext (same design tension as documents' `expiryDate` — see [Database Schema](../docs/10-database-schema.md)), so `GET /v1/reminders/due-soon` (`src/modules/bills/bills.routes.ts`) computes this at read time rather than storing a status a background job would need to keep in sync — it's always correct relative to "now" with no extra moving parts. This endpoint is the query logic a real push-notification scheduler would call on a timer; no such scheduler/worker process is wired up yet since it needs a deployment target (see "What's deliberately not here yet" below) and a Firebase project for actual FCM/APNs delivery — `POST /v1/devices/:deviceId/push-token` persists the token so it's ready once that exists.

## Security properties actually verified (not just claimed)

Manually smoke-tested end-to-end (throwaway scripts, not checked in — see session history for the exact test code):

**Module 1:**
- Signup/login work; wrong password → `401`; missing auth header on sync → `401`.
- Pushed encrypted transaction data round-trips correctly through push → Postgres → pull, and the wire response never contains the plaintext test value used, confirming the API layer only ever handles ciphertext.
- **Cross-tenant guard:** a transaction payload referencing another user's `accountId` is rejected, not silently linked.
- **Id-hijack guard:** a different user attempting to `update` an id they don't own is rejected with `FORBIDDEN` and the original row is provably untouched.
- **Conflict resolution:** a push with an older `clientUpdatedAt` than the server's current `updatedAt` is returned as a `conflict`, not silently applied.
- **Soft delete:** surfaces to `pull` as `{ op: "delete", payload: null }`.

**Module 2 (Vault):**
- Requesting a step-up challenge before registering a device key is rejected (`DEVICE_KEY_NOT_REGISTERED`).
- A correctly-signed challenge yields a step-up token; **replaying the same signature against the same (now-consumed) challenge is rejected** (single-use enforced).
- A signature from the *wrong* keypair is rejected — a stolen access token doesn't help an attacker who doesn't also hold the device's private key.
- Uploading or downloading a document's file **without** a step-up token is rejected with `401 STEP_UP_REQUIRED`, even when the caller has a perfectly valid access token and the file already exists.
- Downloaded bytes exactly match uploaded bytes (blob storage round-trip is lossless).
- After upload, `pull` correctly reflects `hasFile: true` and the right `fileSizeBytes` — confirmed the raw-SQL `sync_version` bump (drawn from Postgres's real sequence via `pg_get_serial_sequence`, not a naive `+1`) doesn't collide with the normal autoincrement path.
- Access-log POST/GET work and correctly record the action.

**Module 3 (Bills):**
- Reminders due yesterday/today/in 40 days/in 400 days classify as `overdue`/`due_today`/`upcoming`/(excluded) respectively, and results sort overdue-first — verified against real wall-clock dates, not mocked time.
- The default 60-day horizon correctly excludes a far-future reminder; widening `withinDays` still correctly excludes one further out than the requested window.
- **Cross-tenant guards on both new FK types:** a reminder linking to another user's document is rejected; a reminder claiming a match against another user's transaction is rejected. The same reminder succeeds when it references the *same* user's own document/transaction.
- A paid reminder disappears from `due-soon` (it's `status: "unpaid"`-filtered), confirming the read-time classification and the write path agree.
- Registering a push token for your own device succeeds; attempting to register one for another user's device is rejected (`404`, not leaked as `403` — avoids confirming the device id exists at all).

Still **not** covered by any automated test yet (do this before real user data ever touches this service): an actual checked-in test suite, rate limiting, and the full [Security Architecture](../docs/14-security-architecture.md) review gate ([Roadmap Sprint 7](../docs/16-roadmap.md)).

## Running locally

Requires Docker (for Postgres) and Node 20+.

```bash
cp .env.example .env
npm install
npm run db:up              # starts Postgres in Docker on host port 5433
                            # (not 5432 - avoids colliding with any existing local Postgres)
npx prisma migrate dev      # applies the schema
npm run dev                 # starts the API on http://localhost:3000
```

Health check: `curl http://localhost:3000/health`

Uploaded document blobs land under `backend/storage/documents/` (gitignored) — the local stand-in for S3, see `src/storage/blobStorage.ts`.

## What's deliberately not here yet

All three core-module backends (PFM, Vault, Bills) exist, and as of `../mobile` landing all three modules, the real Flutter app now exercises every one of them for real (not just scripted HTTP calls standing in for a client) — see `../mobile/README.md`. Still missing, in rough order of "next thing to build":

- **Actual push notification delivery** — tokens are stored (Module 3) and the due-soon query logic exists, but nothing calls FCM/APNs yet; needs a Firebase project (external account setup, same status as AWS).
- **A scheduler/worker process** to call the due-soon logic on a timer and trigger notifications — needs a deployment target to run on.
- The E2E Master Key multi-device wrapping/handoff flow (distinct from the Vault step-up device key built here) — see [Security Architecture §2.1](../docs/14-security-architecture.md).
- Real AWS deployment (Cognito, RDS, S3, Fargate/Terraform) — this runs against local Docker Postgres + local filesystem storage only; see [`../docs/18-deployment-plan.md`](../docs/18-deployment-plan.md) for the target AWS Free-Tier-oriented setup once account access is available.
- Automated test suite — see [`../docs/17-testing-strategy.md`](../docs/17-testing-strategy.md) for what should exist before this is trusted with real data. Everything verified above was manual/scripted, not a checked-in regression suite.
