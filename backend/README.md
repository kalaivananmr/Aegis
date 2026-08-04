# Aegis Backend — Module 1 (PFM) + Module 2 (Vault) APIs

Implements the sync API described in [`../docs/12-api-specifications.md`](../docs/12-api-specifications.md) for:
- **Module 1 (PFM):** accounts, categories, transactions, budgets.
- **Module 2 (Vault):** document metadata sync + step-up-gated encrypted file storage.

See [`../docs/10-database-schema.md`](../docs/10-database-schema.md) for the data model this mirrors.

## What this is (and isn't)

This is a **sync backend**, not a plain CRUD API — the Flutter app (not yet built) is offline-first with local SQLite as its source of truth (per [`../docs/13-system-architecture.md`](../docs/13-system-architecture.md)); this service exists to durably back up and multi-device-sync that data. Sensitive fields (`amountEncrypted`, `nameEncrypted`, `extractedFieldsEncrypted`, the document file blob itself, etc.) arrive and leave as opaque ciphertext — **this service never decrypts anything**. Client-side encryption is the mobile app's responsibility and is out of scope here.

## Module 1 — implementation notes / deliberate deviations from the top-level API spec

- **Per-entity sync cursors, not one global cursor.** Each entity table has its own Postgres auto-increment `sync_version` sequence rather than one shared sequence across tables. `GET /v1/sync/pull` takes `sinceAccounts`/`sinceCategories`/`sinceTransactions`/`sinceBudgets`/`sinceDocuments` query params and returns a `cursor` object with the same shape. Simpler to implement correctly than a cross-table shared sequence; the client just persists whatever cursor object it's given.
- **`create` and `update` are both routed through one idempotent upsert path.** Since the client (offline-first) generates its own UUIDs, "create" and "update" are indistinguishable from the server's perspective — both are `id`-keyed upserts with last-write-wins conflict resolution by `clientUpdatedAt` vs the server row's `updatedAt`.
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

- Bill Reminder entities/routes (Module 3) — additive, same sync-engine pattern, "one adapter file + one registry line" per `src/modules/sync/registry.ts`.
- The E2E Master Key multi-device wrapping/handoff flow (distinct from the Vault step-up device key built here) — see [Security Architecture §2.1](../docs/14-security-architecture.md).
- Real AWS deployment (Cognito, RDS, S3, Fargate/Terraform) — this runs against local Docker Postgres + local filesystem storage only; see [`../docs/18-deployment-plan.md`](../docs/18-deployment-plan.md) for the target AWS Free-Tier-oriented setup once account access is available.
- Automated test suite — see [`../docs/17-testing-strategy.md`](../docs/17-testing-strategy.md) for what should exist before this is trusted with real data.
