# Entity-Relationship Diagram (Phase 1 MVP)

Corresponds to [Database Schema](10-database-schema.md). Encryption annotations omitted here for readability — refer to the schema doc for which fields are ciphertext.

```mermaid
erDiagram
    USERS ||--o{ DEVICES : owns
    USERS ||--o{ ACCOUNTS : owns
    USERS ||--o{ TRANSACTIONS : owns
    USERS ||--o{ BUDGETS : owns
    USERS ||--o{ DOCUMENTS : owns
    USERS ||--o{ REMINDERS : owns
    USERS ||--o{ SUBSCRIPTIONS : has
    USERS ||--o{ CATEGORIES : "customizes (optional)"
    USERS }o--o| HOUSEHOLDS : "belongs to (Phase 3)"

    ACCOUNTS ||--o{ TRANSACTIONS : records
    CATEGORIES ||--o{ TRANSACTIONS : classifies
    CATEGORIES ||--o{ BUDGETS : "budgeted for"
    CATEGORIES }o--o| CATEGORIES : "parent of"

    DOCUMENTS ||--o{ DOCUMENT_ACCESS_LOG : "accessed via"
    DOCUMENTS ||--o{ REMINDERS : "optionally linked from"

    REMINDERS }o--o| TRANSACTIONS : "auto-matched to"

    DEVICES ||--o{ DOCUMENT_ACCESS_LOG : "logged from"

    HOUSEHOLDS ||--o{ USERS : "will contain (Phase 3)"

    USERS {
        uuid id PK
        text email
        enum subscription_tier
        uuid household_id FK "nullable, Phase 3"
    }
    DEVICES {
        uuid id PK
        uuid user_id FK
        enum platform
        text public_key
    }
    ACCOUNTS {
        uuid id PK
        uuid user_id FK
        bytea name_encrypted
        enum type
    }
    TRANSACTIONS {
        uuid id PK
        uuid user_id FK
        uuid account_id FK
        uuid category_id FK
        enum direction
        bytea amount_encrypted
        enum source
    }
    CATEGORIES {
        uuid id PK
        uuid user_id FK "nullable = system default"
        text name
        uuid parent_category_id FK
    }
    BUDGETS {
        uuid id PK
        uuid user_id FK
        uuid category_id FK
        bytea amount_encrypted
    }
    DOCUMENTS {
        uuid id PK
        uuid user_id FK
        enum document_type
        text file_ref
        date expiry_date
    }
    DOCUMENT_ACCESS_LOG {
        uuid id PK
        uuid document_id FK
        uuid user_id FK
        uuid device_id FK
        enum action
    }
    REMINDERS {
        uuid id PK
        uuid user_id FK
        uuid linked_document_id FK
        uuid last_matched_transaction_id FK
        enum type
        enum status
    }
    SUBSCRIPTIONS {
        uuid id PK
        uuid user_id FK
        enum tier
        enum status
    }
    HOUSEHOLDS {
        uuid id PK
        uuid owner_user_id FK
    }
```

## Notes

- `HOUSEHOLDS ||--o{ USERS` and `USERS }o--o| HOUSEHOLDS` together represent that a household has many member users, and a user optionally belongs to one household — the schema is present now but semantically inert until Phase 3 Family Mode defines sharing/permission rules on top of it (see [Feature Prioritization](01-feature-prioritization.md)).
- `REMINDERS }o--o| TRANSACTIONS` is the auto-match relationship (FR-BILL-04) — optional and set by the matching heuristic, never required.
- Phase 3/4 entities (Assets, Password Vault Entries, Warranty Items, Emergency Kit, Goals, Tax Documents, Bank Aggregator Links) are intentionally omitted — each gets its own ER addendum when that phase's PRD is written, to avoid speculative schema design against requirements that haven't been detailed yet.
