# Technology Stack Recommendation

## 1. Mobile Client

| Layer | Choice | Why |
|---|---|---|
| Framework | **Flutter (Dart), latest stable** | Per your decision — single codebase for Android+iOS, best solo-founder velocity trade-off vs. React Native (comparable ecosystem, generally better raw performance for animation-heavy fintech UI) and vs. fully native (ruled out for solo bandwidth reasons). |
| State management | **Riverpod** | Compile-safe, testable, less ceremony than Bloc; large community/documentation base which materially helps AI-assisted coding accuracy. |
| Local database | **Drift** (SQLite wrapper) | Typed queries, migration tooling, mirrors the relational [Database Schema](10-database-schema.md) directly; alternative considered: Isar (faster, but smaller ecosystem/less AI-training-data coverage — Drift preferred for solo-dev support). |
| Navigation | **go_router** | Official Flutter-team-maintained, deep-linking support needed for Dashboard → detail jumps ([Navigation Flow](08-navigation-flow.md)). |
| Native bridging | Platform Channels + **Pigeon** (type-safe codegen for the channel interface) | Reduces hand-written boilerplate/bugs at the Dart↔Kotlin/Swift boundary — the highest-risk integration point per [System Architecture §2](13-system-architecture.md). |
| OCR | **Google ML Kit Text Recognition** (Android), **Apple Vision** (iOS) | Both on-device, free, no per-call cost — aligns with the on-device-AI-first commitment. |
| Biometrics/Keystore | `local_auth` (Flutter plugin) + direct native Keystore/Keychain access for key material | `local_auth` alone doesn't expose the secure-hardware-backed key storage needed for §2 of [Security Architecture](14-security-architecture.md) — a small custom native module is required alongside it. |
| Local encryption | AES-256-GCM via a vetted crypto library (`pointycastle`/`cryptography` Dart package, or delegate to native platform crypto APIs for hardware acceleration) | Do not hand-roll cryptographic primitives — use audited libraries throughout. |
| Charts | `fl_chart` or `syncfusion_flutter_charts` (community vs. commercial-license trade-off — start with `fl_chart`, free and sufficient for MVP report/dashboard charts) | |
| PDF/Excel export | `pdf` + `printing` packages (PDF), `excel` package (XLSX) | Both pure-Dart, on-device generation — no server round-trip needed for FR-PFM-08. |
| Push notifications | `firebase_messaging` (FCM, also routes to APNs via Firebase) | Single integration point for both platforms' push delivery. |
| Local notifications | `flutter_local_notifications` | For on-device-scheduled reminders/budget alerts that must fire without connectivity. |

## 2. Backend

| Layer | Choice | Why |
|---|---|---|
| Runtime | **Node.js (TypeScript) or Go** on AWS Fargate | TypeScript recommended for a solo founder already thinking in a JS/Dart-adjacent ecosystem and for AI-coding-tool ergonomics (huge training corpus, strong tooling); Go is a valid alternative if you have prior Go experience and want stronger performance guarantees — pick one and don't split effort. |
| API framework | Fastify (Node) or Fiber (Go) | Lightweight, fast, good TypeScript-first developer experience if Node is chosen. |
| Database | **AWS RDS PostgreSQL** | Relational integrity for the sync/auth/billing model in [Database Schema](10-database-schema.md); JSONB support covers the semi-structured fields (`due_rule`, extracted-field envelopes). |
| ORM | Prisma (Node) or sqlc/GORM (Go) | Type-safe query layer, migration tooling. |
| Object storage | **AWS S3** | Encrypted document blobs, export archives, backups. |
| Auth | **AWS Cognito** | Recommended over hand-rolled auth for a solo founder — offloads password storage, MFA, and OAuth (Apple/Google Sign-In) plumbing to a managed, audited service. |
| Async jobs/queues | **AWS SQS** + worker on Fargate/Lambda | Export generation, receipt validation, reminder scheduling. |
| Secrets | **AWS Secrets Manager** | DB credentials, third-party API keys. |
| Key management (server-side envelope layer) | **AWS KMS** | Wraps already-client-encrypted blobs for defense-in-depth; server-side keys never substitute for the client-side Master Key model in [Security Architecture](14-security-architecture.md). |
| CI/CD | **GitHub Actions** | Free tier sufficient at MVP scale; deploys to Fargate via ECR image push. |
| IaC | **Terraform** | Reproducible infra, essential even for a solo founder to avoid undocumented click-ops config drift. |
| Observability | **CloudWatch** (logs/metrics/alarms) + **Sentry** (error tracking, client + server) | |
| Push delivery | **Firebase Cloud Messaging** (routes to both FCM and APNs) | |

## 3. AI/ML (Phase 2+, noted now for stack continuity)

| Capability | Approach |
|---|---|
| On-device categorization model | TensorFlow Lite (Android) / Core ML (iOS) — a small classifier trained on category-labeling patterns, shipped as a bundled/updatable model asset, not a cloud call. |
| Cloud AI (chatbot, advisor, monthly summary) | Anthropic Claude API (Claude models) for natural-language features — chosen for strong reasoning/summarization quality and straightforward SDK integration; data sent is minimized/redacted per the opt-in consent model in [Security Architecture](14-security-architecture.md), never raw SMS/document content. |
| Fraud-signal detection | Start with on-device heuristics (rule-based anomaly flags — unusual amount, unusual sender); escalate to a proper ML model only once there's a labeled dataset of real fraud/non-fraud signals from actual usage. |

## 4. Third-Party Services

| Need | Service |
|---|---|
| Crash/error reporting | Sentry |
| Analytics (privacy-respecting, minimal PII) | PostHog (self-hostable, aligns with privacy positioning) or Firebase Analytics (simpler, more third-party data sharing — weigh against the trust positioning in [Product Vision](00-product-vision.md) before choosing) |
| Subscription billing validation | Native Play Billing / StoreKit APIs + server-side receipt validation (§7 in [API Specifications](12-api-specifications.md)) — consider RevenueCat as a managed layer over both stores to cut solo-dev billing-integration time significantly |
| Customer support | A lightweight helpdesk (e.g., a simple shared inbox at MVP; Zendesk/Intercom-class tooling only once support volume justifies the cost) |
| Password breach-list check (signup) | Have I Been Pwned API (k-anonymity model — never sends the actual password) |

## 5. Explicitly Rejected / Deferred Options (with rationale)

| Option | Verdict |
|---|---|
| React Native | Rejected — Flutter chosen instead per your decision; noted here only so the choice isn't silently revisited later without cause. |
| Firebase/Supabase as the primary backend | Rejected — you chose full custom AWS backend from day one; Firebase remains in the stack narrowly for push messaging (FCM), not as the data backend. |
| Microservices split at MVP | Deferred — start with one Fargate service; split only when a specific component (e.g., AI inference) has genuinely different scaling needs. |
| GraphQL API | Rejected in favor of REST+sync — the sync-log pattern in [API Specifications](12-api-specifications.md) doesn't benefit from GraphQL's flexible-querying strength and would add unneeded complexity. |
