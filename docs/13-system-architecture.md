# System Architecture (Phase 1 MVP)

## 1. High-Level Architecture

```mermaid
flowchart TB
    subgraph Device["Mobile Device (Android/iOS)"]
        UI[Flutter UI + State Mgmt]
        LocalDB[(Local SQLite\nDrift/Isar - encrypted at rest via OS keystore-wrapped key)]
        SMSPlugin["Native Plugin: SMS Reader (Android only)"]
        OCRPlugin["Native Plugin: OCR\n(ML Kit / Vision framework)"]
        BiometricPlugin["Native Plugin: Biometric/Keystore"]
        CryptoLayer["Client Crypto Layer\n(encrypt/decrypt, key derivation)"]
        SyncEngine[Sync Engine]

        SMSPlugin --> UI
        OCRPlugin --> UI
        UI --> LocalDB
        UI --> CryptoLayer
        CryptoLayer --> LocalDB
        BiometricPlugin --> UI
        LocalDB --> SyncEngine
    end

    subgraph AWS["AWS Backend"]
        APIGW[API Gateway]
        AuthSvc[Auth Service\nCognito or custom]
        SyncSvc[Sync Service]
        BillingSvc[Billing Service]
        NotifSvc[Notification Scheduler]
        S3[(S3 - encrypted blobs)]
        RDS[(RDS Postgres)]
        SQS[SQS - async jobs]
    end

    SyncEngine <--> APIGW
    APIGW --> AuthSvc
    APIGW --> SyncSvc
    APIGW --> BillingSvc
    SyncSvc --> RDS
    SyncSvc --> S3
    NotifSvc --> RDS
    NotifSvc -->|FCM/APNs| PushSvc[Push Notification Gateways]
    SQS --> NotifSvc
    AuthSvc --> RDS

    PushSvc --> Device
```

## 2. Client Architecture (Flutter)

- **Framework:** Flutter (Dart) for ~85%+ of the codebase — all UI, navigation, state management, business logic, local persistence orchestration.
- **State management:** Riverpod (recommended over Bloc/Provider for a solo dev — less boilerplate, strong testability, good AI-code-assist ergonomics since it's a widely-documented, conventional pattern).
- **Local persistence:** SQLite via Drift (typed, migration-friendly), mirroring the [Database Schema](10-database-schema.md) logical model minus server-only sync-envelope columns.
- **Native platform channels** (the only non-Flutter code, kept minimal and behind a clean Dart-facing interface):
  1. **SMS Reader (Android only):** reads SMS inbox via `ContentResolver`/`SmsManager` read permission, delivers new messages to Dart via an event channel. No iOS equivalent exists — the Dart layer treats this plugin as optional/absent.
  2. **OCR:** Google ML Kit Text Recognition (Android), Apple Vision framework (iOS) — both on-device, wrapped behind one Dart interface (`OcrService.recognize(image) → RawText`), so the Flutter layer's field-extraction logic (parsing raw text into structured document fields) is shared, platform-agnostic Dart code.
  3. **Biometric/Keystore:** `local_auth`-style plugin for biometric prompts, plus direct Android Keystore / iOS Keychain/Secure Enclave access for key storage (see [Security Architecture](14-security-architecture.md)).
- **On-device SMS parsing engine:** pure Dart, a pattern-library-driven parser (bank sender ID → regex/template) — deliberately implemented in Dart, not native, so the pattern library can be updated via a remote-config-style content update without an app store release cycle (a meaningful operational win for a solo founder maintaining coverage across many banks).

## 3. Backend Architecture (AWS)

Chosen per your decision to run a full custom backend on AWS from day one; sequenced to avoid over-engineering for a solo founder pre-scale.

| Component | AWS Service | Notes |
|---|---|---|
| API layer | API Gateway + Lambda (or a single containerized service on ECS Fargate if Lambda cold-start latency proves problematic for sync endpoints) | Recommend starting with **Fargate + a monolithic service** (one deployable, simpler solo-ops) over a Lambda-per-endpoint microservices split — revisit decomposition only when a specific component needs independent scaling. |
| Database | RDS Postgres (Multi-AZ deferred to post-MVP; single-AZ + automated backups acceptable at MVP scale per [SRS NFR-AVAIL-01](04-srs.md)) | Encrypted at rest (RDS encryption), row-level `user_id` scoping enforced in application layer (Postgres RLS as a defense-in-depth addition, not a substitute for app-layer checks) |
| Encrypted blob storage | S3 (documents, backups) | Server-side encryption (SSE-S3 or SSE-KMS) as defense-in-depth *underneath* the client-side encryption already applied — belt and suspenders, not a substitute |
| Auth | Cognito (recommended) or custom JWT service | Cognito reduces solo-dev auth-security surface area significantly; custom only if Cognito's pricing/flexibility becomes a blocker |
| Async jobs (export generation, reminder scheduling, receipt validation retries) | SQS + a worker (Fargate task or Lambda) | |
| Push notifications | SNS (or direct FCM/APNs SDK calls from the notification worker) | |
| Secrets/keys | AWS KMS (for server-side envelope encryption of already-client-encrypted blobs), Secrets Manager (API keys, DB creds) | |
| Observability | CloudWatch (logs/metrics/alarms), plus a lightweight error-tracking tool (e.g., Sentry) wired into both client and backend | |
| CDN/static | CloudFront (for any marketing site / app-store assets, not core app traffic) | |

## 4. Data Flow: SMS-to-Transaction (Illustrative Critical Path)

```mermaid
sequenceDiagram
    participant SMS as Android SMS Provider
    participant Plugin as Native SMS Plugin
    participant Parser as Dart SMS Parser
    participant DB as Local SQLite
    participant Sync as Sync Engine
    participant API as Backend Sync API

    SMS->>Plugin: New message broadcast
    Plugin->>Parser: raw SMS text + sender
    Parser->>Parser: match against bank pattern library
    alt matched
        Parser->>DB: insert Transaction (encrypted)
        DB->>Sync: mark dirty
        Sync->>API: POST /sync/push (encrypted payload)
    else unmatched
        Parser->>DB: insert into Unparsed Queue
    end
```

Critically: **the raw SMS text itself is never synced to the backend** — only the derived, encrypted transaction record. This is the concrete implementation of NFR-SEC-02 and the on-device-AI-first commitment from the [Product Vision](00-product-vision.md).

## 5. Data Flow: Document Capture-to-Vault

1. Camera capture → on-device OCR (native plugin) → raw text → Dart field-extraction (per document-type template) → user confirmation screen.
2. On save: image file encrypted client-side (per-document data key, itself wrapped by the user's master key — see Security Architecture) → uploaded to S3 via a pre-signed URL obtained from the backend → metadata (encrypted fields, plaintext `document_type`/`expiry_date`) synced via `/sync/push`.
3. Retrieval requires a fresh step-up token (`/auth/step-up`) before the backend issues a signed download URL — enforced server-side, not just client-side UI gating.

## 6. Offline-First & Sync Model

- Local SQLite is the **source of truth for the UI** at all times — every screen reads local data; the app is fully functional with zero connectivity except for cloud backup/multi-device sync and server-computed reminder scheduling.
- Sync Engine runs on: app foreground, periodic background fetch (OS-scheduled, battery-respectful intervals), and immediately after any local mutation when connectivity is available.
- Conflict resolution per [API Specifications §3](12-api-specifications.md).

## 7. Notification Pipeline

- **Local notifications** (budget threshold crossed, offline-computed reminder due) are scheduled entirely on-device — work with zero connectivity.
- **Server-triggered notifications** (reminder due-soon computed server-side as a cross-device-consistent fallback, subscription renewal, security alerts like "new device login") are computed by the backend's Notification Scheduler and delivered via FCM/APNs.
- Both paths respect the per-category preferences in `/notifications/preferences`.

## 8. Why This Architecture Fits a Solo, AI-Assisted Founder

- Single Flutter codebase minimizes surface area to build/maintain/keep AI-coding-tool context on.
- A monolithic Fargate backend service (not microservices) minimizes deployment/ops complexity for one person, while AWS-managed services (Cognito, RDS, S3, SQS) offload undifferentiated heavy lifting.
- The sync-protocol-as-the-API pattern (§3 in [API Specifications](12-api-specifications.md)) means adding new entity types in later phases (Password Vault, Asset Tracker, etc.) is additive to an existing mechanism, not a new API surface each time.
