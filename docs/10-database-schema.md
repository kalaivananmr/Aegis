# Database Schema (Phase 1 MVP)

## 1. Design Principles

1. **Client-side encryption first.** Sensitive payloads (transaction details beyond aggregate amounts, document images/fields, notes) are encrypted **on-device** before ever reaching the backend. The server stores ciphertext + non-reversible metadata needed for sync/indexing — it does not hold plaintext PII/financial detail. See [Security Architecture](14-security-architecture.md) for the key-management model this schema assumes.
2. **Local-first, server-as-sync-and-backup.** The canonical on-device store is SQLite (via Drift/Isar in Flutter) with the same logical schema as below, minus the encryption-envelope columns (those only matter for the wire/backup format). This document specifies the **backend (AWS RDS Postgres)** schema, which mirrors the local schema for sync purposes.
3. Every table has `id` (UUID), `user_id` (owner, except `users`/`households` themselves), `created_at`, `updated_at`, `deleted_at` (soft delete, for sync tombstones) unless noted.
4. Amounts stored as integer minor units (paise/cents) to avoid floating-point error, with a `currency` column (ISO 4217) per the global-launch requirement.

## 2. Core Tables

### `users`
| Column | Type | Notes |
|---|---|---|
| id | UUID (PK) | |
| email | text, unique | |
| password_hash | text | Argon2id; only used for the password-derived key-wrapping path, see Security Architecture |
| auth_provider | enum(email, apple, google) | |
| household_id | UUID, nullable, FK → households.id | Null until Family Mode (Phase 3) |
| locale | text | default 'en' |
| subscription_tier | enum(free, plus, family) | |
| mfa_enabled | boolean | |
| created_at, updated_at | timestamptz | |

### `devices`
| Column | Type | Notes |
|---|---|---|
| id | UUID (PK) | |
| user_id | UUID, FK | |
| platform | enum(android, ios) | |
| push_token | text | FCM/APNs token |
| public_key | text | Device's public key for E2E key-wrapping (see Security Architecture) |
| last_seen_at | timestamptz | |
| revoked_at | timestamptz, nullable | For remote sign-out |

### `accounts` (bank/cash/card accounts, PFM)
| Column | Type | Notes |
|---|---|---|
| id | UUID (PK) | |
| user_id | UUID, FK | |
| name_encrypted | bytea | Client-encrypted (e.g., "HDFC Salary") |
| type | enum(bank, cash, card, credit_card) | Not sensitive, kept plaintext for query/filter |
| sms_sender_pattern | text, nullable | e.g. "HDFCBK" — used client-side only; stored server-side only if cloud backup enabled, still encrypted |
| currency | char(3) | |
| starting_balance_encrypted | bytea | |
| created_at, updated_at, deleted_at | | |

### `transactions`
| Column | Type | Notes |
|---|---|---|
| id | UUID (PK) | |
| user_id | UUID, FK | |
| account_id | UUID, FK → accounts.id | |
| direction | enum(credit, debit) | Kept plaintext — needed for aggregate sync conflict resolution without decryption |
| amount_minor | bigint | Kept plaintext at backend **only if** user has opted into cloud-computed aggregates (see NFR-SEC-02 tension note below); otherwise `amount_encrypted` |
| amount_encrypted | bytea, nullable | Used when full zero-knowledge mode is active |
| category_id | UUID, FK → categories.id, nullable | |
| counterparty_encrypted | bytea | |
| note_encrypted | bytea, nullable | |
| source | enum(sms, manual, import) | |
| occurred_at | timestamptz | |
| is_recurring_candidate | boolean | Set by on-device heuristic, synced as a flag only |
| created_at, updated_at, deleted_at | | |

> **Design tension flagged explicitly:** storing `amount_minor` and `direction` in plaintext at the backend enables server-side report aggregation and cross-device conflict resolution without a decrypt round-trip, but is not strictly zero-knowledge. This is the concrete instance of the [Product Vision's guiding principle](00-product-vision.md) trade-off — the default should be full client-side encryption (`amount_encrypted` only) with aggregation computed on-device and only encrypted blobs synced; revisit only if performance/UX data justifies the weaker guarantee. **Recommendation: ship with `amount_encrypted` only; do not populate plaintext `amount_minor` at backend in MVP.**

### `categories`
| Column | Type | Notes |
|---|---|---|
| id | UUID (PK) | |
| user_id | UUID, FK, nullable | Null = system default category, shared across users |
| name | text | Not sensitive (e.g., "Groceries") |
| icon | text | |
| parent_category_id | UUID, nullable, self-FK | |

### `budgets`
| Column | Type | Notes |
|---|---|---|
| id | UUID (PK) | |
| user_id | UUID, FK | |
| category_id | UUID, FK | |
| period | enum(monthly) | Phase 1 supports monthly only |
| amount_encrypted | bytea | |
| alert_thresholds | int[] | e.g. {80,100,120} — not sensitive |
| created_at, updated_at | | |

### `documents` (Vault)
| Column | Type | Notes |
|---|---|---|
| id | UUID (PK) | |
| user_id | UUID, FK | |
| document_type | enum(aadhaar, pan, passport, driving_licence, voter_id, ration_card, insurance, vehicle, bank_detail, card, medical, education, property, contact, other) | Plaintext — needed for category browsing without decryption |
| file_ref | text | S3 object key; object itself is encrypted (see Security Architecture) |
| extracted_fields_encrypted | bytea | JSON blob of OCR'd fields, client-encrypted |
| tags_encrypted | bytea | |
| search_tokens | text[] | Blind-index / HMAC tokens for encrypted search — see Security Architecture §Searchable Encryption |
| expiry_date | date, nullable | **Kept plaintext** — required for server-side push-notification scheduling (see tension note below) |
| created_at, updated_at, deleted_at | | |
| last_accessed_at | timestamptz | For the user-visible access log (FR-VAULT-10) |

> **Design tension flagged explicitly:** `expiry_date` is stored in plaintext specifically so the backend notification scheduler can query "what expires in the next 30 days" without decrypting anything. This leaks *that a document with some expiry exists on some date* but not *what* the document is. This is judged an acceptable, minimal exception to the zero-knowledge principle — confirm this reasoning explicitly during the Phase 1 security review rather than treating it as settled.

### `document_access_log`
| Column | Type | Notes |
|---|---|---|
| id | UUID (PK) | |
| document_id | UUID, FK | |
| user_id | UUID, FK | |
| action | enum(view, export, share) | |
| device_id | UUID, FK | |
| occurred_at | timestamptz | |

### `reminders` (Bills)
| Column | Type | Notes |
|---|---|---|
| id | UUID (PK) | |
| user_id | UUID, FK | |
| type | enum(credit_card, loan_emi, electricity, water, gas, internet, mobile_recharge, insurance, school_fees, rent, property_tax, vehicle_insurance, vehicle_service, passport_renewal, dl_renewal, investment, other) | |
| title_encrypted | bytea | |
| amount_estimate_encrypted | bytea, nullable | |
| due_rule | jsonb | e.g. `{"freq":"monthly","day":5}` — not sensitive |
| lead_time_days | int[] | e.g. {30,7,1} |
| linked_document_id | UUID, FK → documents.id, nullable | |
| status | enum(upcoming, due, overdue, paid) | |
| last_matched_transaction_id | UUID, FK → transactions.id, nullable | |
| created_at, updated_at, deleted_at | | |

### `subscriptions` (billing)
| Column | Type | Notes |
|---|---|---|
| id | UUID (PK) | |
| user_id | UUID, FK | |
| tier | enum(free, plus, family) | |
| store | enum(play_store, app_store) | |
| store_transaction_id | text | |
| status | enum(active, canceled, expired, in_grace_period) | |
| current_period_end | timestamptz | |

### `households` (schema present at MVP for forward-compatibility; unused until Phase 3 Family Mode)
| Column | Type | Notes |
|---|---|---|
| id | UUID (PK) | |
| owner_user_id | UUID, FK | |
| created_at | timestamptz | |

## 3. Indexing Notes

- `transactions(user_id, occurred_at DESC)` — primary access pattern (list/paginate by recency).
- `transactions(user_id, account_id, occurred_at DESC)` — per-account view.
- `documents(user_id, document_type)` — category browsing.
- `documents USING GIN(search_tokens)` — encrypted search token lookup.
- `reminders(user_id, status, due_rule)` — dashboard "upcoming/due/overdue" queries; note `status` is a plaintext-derived cache updated by a scheduled job, not computed from encrypted `due_rule` alone (due_rule itself isn't sensitive, so this is fine to keep plaintext).

## 4. What Is Deliberately Not in This Schema (Phase 1)

Asset Tracker, Password Vault, Warranty Manager, Family Mode sharing/permission tables, Emergency Kit, Goal Planner, Tax Center, and Bank Aggregator connection tables are **Phase 3/4** and intentionally excluded here — see [ER Diagram](11-er-diagram.md) note and [Feature Prioritization](01-feature-prioritization.md). Adding them prematurely would bloat the MVP migration surface for no Phase 1 benefit; `households` is the one forward-compatibility exception, added now because retrofitting a nullable FK later is materially cheaper than retrofitting sharing semantics after real data exists.
