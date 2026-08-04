# Aegis Backend — Module 1 (PFM) Sync API

Implements the sync API described in [`../docs/12-api-specifications.md`](../docs/12-api-specifications.md) §2–3 for the Personal Finance Manager entities: accounts, categories, transactions, budgets. See [`../docs/10-database-schema.md`](../docs/10-database-schema.md) for the data model this mirrors.

## What this is (and isn't)

This is a **sync backend**, not a plain CRUD API — the Flutter app is offline-first with local SQLite as its source of truth (per [`../docs/13-system-architecture.md`](../docs/13-system-architecture.md)); this service exists to durably back up and multi-device-sync that data. Sensitive fields (`amountEncrypted`, `nameEncrypted`, `counterpartyEncrypted`, etc.) arrive and leave as opaque base64 ciphertext — **this service never decrypts anything**. Client-side encryption is the mobile app's responsibility (not yet built) and is out of scope here.

## Implementation notes / deliberate deviations from the top-level API spec

- **Per-entity sync cursors, not one global cursor.** Each entity table has its own Postgres auto-increment `sync_version` sequence rather than one shared sequence across tables. `GET /v1/sync/pull` takes `sinceAccounts`/`sinceCategories`/`sinceTransactions`/`sinceBudgets` query params and returns a `cursor` object with the same shape. Simpler to implement correctly than a cross-table shared sequence; the client just persists whatever cursor object it's given.
- **`create` and `update` are both routed through one idempotent upsert path.** Since the client (offline-first) generates its own UUIDs, "create" and "update" are indistinguishable from the server's perspective — both are `id`-keyed upserts with last-write-wins conflict resolution by `clientUpdatedAt` vs the server row's `updatedAt`.
- **Auth is self-rolled JWT + Argon2id, not AWS Cognito**, for now — Cognito requires a provisioned AWS User Pool, which needs real AWS account access (see the root README/roadmap note on AWS Free Tier setup being a separate follow-up step). This auth module is written to be swapped for Cognito later without touching the sync engine — only `middleware/authenticate.ts` and `modules/auth/*` would change.

## Security properties actually verified (not just claimed)

Manually smoke-tested end-to-end (see git history / session notes for the scripts used — not checked in as they were throwaway):
- Signup/login work; wrong password → `401`; missing auth header on sync → `401`.
- Pushed encrypted transaction data round-trips correctly through push → Postgres → pull, and the wire response never contains the plaintext test value used ("Swiggy"), confirming the API layer only ever handles ciphertext.
- **Cross-tenant guard:** a transaction payload referencing another user's `accountId` is rejected (`VALIDATION` error), not silently linked.
- **Id-hijack guard:** a different user attempting to `update` an id they don't own is rejected with `FORBIDDEN` and the original row is provably untouched — this closes the "client-generated UUID collision" hole described in `src/modules/sync/types.ts`.
- **Conflict resolution:** a push with an older `clientUpdatedAt` than the server's current `updatedAt` is returned as a `conflict`, not silently applied (last-write-wins protects the *newer* write, it doesn't mean "last request wins").
- **Soft delete:** a deleted row is excluded from normal reads implicitly and surfaces to `pull` as `{ op: "delete", payload: null }`.

Still **not** covered by any automated test yet (do this before real user data ever touches this service): an actual test suite (this was manual smoke-testing only), rate limiting, and the full [Security Architecture](../docs/14-security-architecture.md) review gate ([Roadmap Sprint 7](../docs/16-roadmap.md)).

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

## What's deliberately not here yet

- Vault (documents/OCR) and Bill Reminder entities/routes — additive, same sync-engine pattern, added when those modules are built (each is "one adapter file + one registry line" per `src/modules/sync/registry.ts`).
- Real AWS deployment (Cognito, RDS, S3, Fargate/Terraform) — this runs against local Docker Postgres only; see [`../docs/18-deployment-plan.md`](../docs/18-deployment-plan.md) for the target AWS Free-Tier-oriented setup once account access is available.
- Automated test suite — see [`../docs/17-testing-strategy.md`](../docs/17-testing-strategy.md) for what should exist before this is trusted with real data.
