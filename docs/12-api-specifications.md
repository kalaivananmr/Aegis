# API Specifications (Phase 1 MVP)

## 1. API Style & Rationale

- **REST + delta-sync**, not per-entity CRUD-only. Because the app is **offline-first** ([SRS NFR-REL-01](04-srs.md)) with a local SQLite store as the source of truth on-device, the backend's primary job is durable **encrypted backup + multi-device sync**, not being the live source of truth for every read. Most endpoints are therefore sync-oriented (`POST /sync/push`, `GET /sync/pull`) rather than one endpoint per screen.
- A small set of true server-authoritative endpoints exist where server logic is required: auth, subscription/billing, push notification registration, and the reminder-due scheduler (server-side, since it must fire even when the app isn't open).
- All endpoints require `Authorization: Bearer <JWT>` except `/auth/*`. All payloads containing sensitive fields carry them as opaque ciphertext (base64) per [Database Schema](10-database-schema.md) — the API layer never decrypts.

## 2. Authentication

| Method | Path | Purpose |
|---|---|---|
| POST | `/auth/signup` | Email+password signup. Returns access + refresh JWT. |
| POST | `/auth/login` | Email+password or OAuth (Apple/Google) login. |
| POST | `/auth/refresh` | Exchange refresh token for new access token. |
| POST | `/auth/biometric-unlock` | Device-local — biometric never touches the API; this endpoint is only called after a *successful local* biometric check, to re-establish an API session without re-entering a password. |
| POST | `/auth/logout` | Revokes refresh token for current device. |
| POST | `/auth/devices/{deviceId}/revoke` | Remote sign-out of another device (from Security Settings). |
| POST | `/auth/recovery/initiate` | Starts account recovery flow — see [Security Architecture §Recovery](14-security-architecture.md) for what is/isn't recoverable under zero-knowledge constraints. |

## 3. Sync (core of the API)

| Method | Path | Purpose |
|---|---|---|
| POST | `/sync/push` | Client pushes a batch of local mutations (creates/updates/soft-deletes) since its last known server cursor, per entity type. Body: `{ cursor, changes: [{entity, op, id, payload_encrypted, client_updated_at}] }`. |
| GET | `/sync/pull?since={cursor}` | Client pulls all remote changes since its last cursor (from other devices or server-side events like a reminder auto-match). Returns new cursor. |
| POST | `/sync/resolve-conflict` | Used only when the server detects a write-write conflict (same entity, overlapping cursor) it cannot resolve with last-write-wins; returns both versions for client-side (user-facing, rare) resolution. |

Sync conflict policy default: **last-write-wins by `client_updated_at`**, except `documents` and `reminders` status transitions, which are additive/append-only where possible (e.g., access log entries never conflict; reminder "paid" status uses a monotonic state machine, not raw overwrite).

## 4. Accounts, Transactions, Budgets, Documents, Reminders

These are **synced entities** — created/read/updated locally first, then synced via §3. The API still exposes direct REST endpoints for cases where a full local sync isn't practical (e.g., web-based account recovery data export, admin/support tooling):

| Method | Path | Purpose |
|---|---|---|
| GET | `/accounts` | List (paginated) — mainly for support/debug tooling and data export, not primary app usage. |
| GET | `/transactions?since=&until=&account_id=` | Server-side filtered fetch — used for cross-device "just logged in on a new phone" initial hydration, not routine reads (those hit local SQLite). |
| GET | `/documents/{id}/file` | Signed, time-limited URL to fetch the encrypted document blob from S3. Requires a fresh step-up auth token (see below). |
| POST | `/documents/{id}/access-log` | Client reports a view/export/share event (FR-VAULT-10) — append-only. |
| GET | `/reminders/due-soon` | Server-computed (uses plaintext `expiry_date`/`due_rule`, see [Database Schema](10-database-schema.md) tension notes) — powers the server-side push-notification scheduler; the client also computes this locally for the Dashboard, so this endpoint is a cross-check/fallback, not the sole source. |

## 5. Step-Up Authentication for Vault Operations

| Method | Path | Purpose |
|---|---|---|
| POST | `/auth/step-up` | Called after a local biometric/PIN re-check specifically for Vault access (FR-VAULT-07); issues a short-lived (e.g., 5 min) step-up token required by `/documents/{id}/file` and any export/share endpoint. Enforces server-side that Vault data access can't happen on a stolen/replayed session token alone. |

## 6. Notifications

| Method | Path | Purpose |
|---|---|---|
| POST | `/devices/{deviceId}/push-token` | Register/update FCM/APNs token. |
| GET | `/notifications/preferences` / `PUT /notifications/preferences` | Per-category toggles (FR-SET-03). |

## 7. Billing / Subscriptions

| Method | Path | Purpose |
|---|---|---|
| POST | `/billing/validate-receipt` | Server-side validation of a Play Store/App Store purchase receipt against Google/Apple's verification API; updates `subscriptions` table. |
| GET | `/billing/status` | Current tier/status for the authenticated user. |
| POST | `/billing/webhook/play-store` , `/billing/webhook/app-store` | Store-initiated renewal/cancellation/refund webhooks. |

## 8. Data Rights (Compliance)

| Method | Path | Purpose |
|---|---|---|
| POST | `/data/export` | Async job — generates a full encrypted export archive (FR-SET-05); returns a job ID, client polls or receives a push notification when ready. |
| POST | `/account/delete` | Initiates account + data deletion (GDPR/DPDP right-to-erasure); soft-delete + grace period per [Security Architecture](14-security-architecture.md), then hard purge. |

## 9. Error Model

Standard envelope for all endpoints:
```json
{
  "error": {
    "code": "STEP_UP_REQUIRED",
    "message": "A fresh biometric/PIN check is required for this action.",
    "request_id": "..."
  }
}
```
Notable error codes: `STEP_UP_REQUIRED` (401-adjacent, distinct from plain auth failure), `SYNC_CONFLICT`, `RECEIPT_VALIDATION_FAILED`, `RATE_LIMITED`.

## 10. Versioning & Rate Limiting

- URL-path versioned: `/v1/...`. Breaking changes bump the version; the app pins a minimum supported API version and prompts force-update if the backend has moved past client compatibility.
- Rate limiting per user+IP on `/auth/*` and `/sync/push` (abuse/DoS protection), generous elsewhere given the local-first read pattern minimizes server read load by design.

## 11. Explicitly Not in Phase 1

AI endpoints (categorization suggestion, chatbot, insights), Password Vault entry endpoints, Asset Tracker price-feed endpoints, Bank Aggregator OAuth/consent endpoints — added with their respective phase's PRD addendum. The sync mechanism in §3 is designed to be entity-agnostic so adding a new synced entity type in a later phase does not require changing the sync protocol itself.
