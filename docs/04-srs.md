# Software Requirements Specification (SRS)

Scope: Phase 1 MVP. Structured loosely on IEEE 830 conventions. Requirement IDs are referenced from [User Stories](06-user-stories.md), [API Specifications](12-api-specifications.md), and [Testing Strategy](17-testing-strategy.md) — treat this document as the canonical ID source; don't renumber without updating those.

## 1. Functional Requirements

### 1.1 Authentication & Onboarding (FR-AUTH)
| ID | Requirement |
|---|---|
| FR-AUTH-01 | System shall support account creation via email + password, with mandatory strong-password policy (min 10 chars, breach-list check against a known-compromised-password database). |
| FR-AUTH-02 | System shall support biometric (fingerprint/Face ID) login as an alternative to password after initial setup. |
| FR-AUTH-03 | System shall require a device PIN as a fallback when biometrics are unavailable/fail. |
| FR-AUTH-04 | System shall enforce an inactivity session timeout (default 5 minutes, user-configurable down to 1 minute or up to 30 minutes) after which biometric/PIN re-auth is required. |
| FR-AUTH-05 | System shall require step-up (fresh) biometric/PIN auth specifically to open the Vault module, independent of overall app session state. |
| FR-AUTH-06 | System shall support account recovery via a documented process that does not compromise zero-knowledge/E2E-encrypted data (see [Security Architecture §Recovery](14-security-architecture.md)). |

### 1.2 Module 1 — Personal Finance Manager (FR-PFM)
| ID | Requirement |
|---|---|
| FR-PFM-01 | System shall request SMS-read permission on Android with an in-context explanation screen preceding the OS dialog. |
| FR-PFM-02 | System shall parse incoming/existing SMS messages on-device against a bank-pattern library to extract: amount, direction, counterparty, account reference, timestamp, balance (if present). |
| FR-PFM-03 | System shall function fully for manual transaction entry when SMS permission is denied or unavailable (iOS). |
| FR-PFM-04 | System shall allow the user to create, edit, and delete manual transactions (amount, date, category, account, note, optional attachment). |
| FR-PFM-05 | System shall support creation of multiple accounts (bank/cash/card) and association of transactions to an account. |
| FR-PFM-06 | System shall categorize transactions via a rule-based (merchant/keyword) engine and allow user override, with an option to apply the override to future matching transactions. |
| FR-PFM-07 | System shall generate daily, weekly, monthly, and yearly aggregate reports (income, expense, net, category breakdown). |
| FR-PFM-08 | System shall export any report view to PDF and Excel formats. |
| FR-PFM-09 | System shall support creation of per-category monthly budgets and trigger a local notification at user-configured spend thresholds. |
| FR-PFM-10 | System shall detect likely recurring expenses via payee+amount+cadence heuristics and flag them for user confirmation. |
| FR-PFM-11 | System shall provide full-text and filtered search across transactions (date range, category, account, amount range). |
| FR-PFM-12 | System shall compute and display a savings figure (income − expense) per period, and support user-defined savings goals with progress tracking. |

### 1.3 Module 2 — Personal Digital Vault (FR-VAULT)
| ID | Requirement |
|---|---|
| FR-VAULT-01 | System shall support document capture via camera (with crop/edge-detection assist) and gallery/file import. |
| FR-VAULT-02 | System shall run on-device OCR to extract key fields per supported document type and present them for user confirmation before saving. |
| FR-VAULT-03 | System shall validate extracted document numbers against known format/checksum rules where applicable, surfacing failures as non-blocking warnings. |
| FR-VAULT-04 | System shall encrypt all document files and extracted metadata at rest using per-user keys (see [Security Architecture](14-security-architecture.md)). |
| FR-VAULT-05 | System shall support tagging (system category + free-form tags) and full-text/tag/category search over documents. |
| FR-VAULT-06 | System shall support setting/confirming an expiry date at save time for expiry-applicable document types and surface reminders at configurable lead times. |
| FR-VAULT-07 | System shall require step-up biometric/PIN authentication to view, export, or share any document. |
| FR-VAULT-08 | System shall support encrypted cloud backup of vault contents, user-toggleable, with clear warning copy when disabled. |
| FR-VAULT-09 | System shall support document deletion with a confirmation step and (if cloud backup enabled) propagate deletion to the backup. |
| FR-VAULT-10 | System shall log (locally, user-visible) every view/export/share access to a document for user auditability. |

### 1.4 Module 3 — Bill & Payment Reminder (FR-BILL)
| ID | Requirement |
|---|---|
| FR-BILL-01 | System shall support creation of reminders across all specified obligation types via type-specific templates. |
| FR-BILL-02 | System shall support recurring reminders with configurable frequency (weekly/monthly/quarterly/annually/custom). |
| FR-BILL-03 | System shall deliver local push notifications at user-configured lead times, plus mandatory due-today and overdue notifications. |
| FR-BILL-04 | System shall attempt to auto-match a Module 1 transaction to a due reminder (payee/amount/date-window heuristic) and mark it paid, with user override. |
| FR-BILL-05 | System shall surface upcoming, due-today, and overdue reminders on the Dashboard, sorted by urgency. |
| FR-BILL-06 | System shall optionally link a reminder to a Vault document (e.g., insurance renewal ↔ policy document). |

### 1.5 Dashboard (FR-DASH)
| ID | Requirement |
|---|---|
| FR-DASH-01 | System shall render total balance, monthly income, monthly expense, savings, upcoming bills, due payments, expiring documents, recent transactions, and a spending chart on a single home screen, computed from local data without requiring a network round-trip. |

### 1.6 Settings (FR-SET)
| ID | Requirement |
|---|---|
| FR-SET-01 | System shall support dark/light/system theme selection. |
| FR-SET-02 | System shall support language selection (English, Hindi at MVP) with all UI strings externalized for future locale addition. |
| FR-SET-03 | System shall support granular (per-category) notification toggles. |
| FR-SET-04 | System shall support enabling/disabling cloud backup and display last-backup timestamp/status. |
| FR-SET-05 | System shall support full data export as an encrypted, user-decryptable archive. |
| FR-SET-06 | System shall support permission review (which OS permissions are granted) and an in-app data-deletion request flow. |

## 2. Non-Functional Requirements (NFR)

| ID | Category | Requirement |
|---|---|---|
| NFR-PERF-01 | Performance | Cold start ≤ 2s on a mid-range reference device (e.g., 4GB RAM, mid-tier SoC, 3 years old). |
| NFR-PERF-02 | Performance | On-device SMS parsing completes within 1s of message receipt. |
| NFR-PERF-03 | Performance | Dashboard initial render uses cached local data; no blocking network call on load. |
| NFR-REL-01 | Reliability | All core read/write operations (view/add transaction, document, reminder) function fully offline; sync reconciles on reconnect. |
| NFR-REL-02 | Reliability | Cloud backup/sync failures are retried with backoff and surfaced to the user, never silently dropped. |
| NFR-SEC-01 | Security | All sensitive data encrypted at rest (AES-256 or equivalent) and in transit (TLS 1.2+). See [Security Architecture](14-security-architecture.md) for full model. |
| NFR-SEC-02 | Security | No sensitive plaintext data (SMS content, document images, extracted PII) transmitted off-device except for explicitly opt-in cloud AI features, data-minimized at the point of transmission. |
| NFR-SEC-03 | Security | Biometric data itself never leaves the OS-provided secure enclave/keystore — Aegis only receives a pass/fail assertion, never raw biometric data. |
| NFR-AVAIL-01 | Availability | Backend services target 99.5% uptime at MVP (single-region, solo-founder-appropriate; revisit SLA as the business scales). |
| NFR-A11Y-01 | Accessibility | Screen-reader labels on all interactive elements; minimum 44×44pt touch targets; WCAG 2.1 AA color contrast. |
| NFR-L10N-01 | Localization | All user-facing strings externalized to resource files; no hardcoded text in UI code. |
| NFR-COMPAT-01 | Compatibility | Android 8.0 (API 26)+ and iOS 15+ at MVP (adjust per current OS version distribution data at build time). |
| NFR-MAINT-01 | Maintainability | Shared Flutter codebase for ≥85% of UI/business logic; native modules isolated behind a documented platform-channel interface (see [System Architecture](13-system-architecture.md)). |
| NFR-COMPL-01 | Compliance | Data handling aligned to DPDP Act 2023 (India) and GDPR (EU) principles from day one: purpose limitation, data minimization, right to access/export/delete. Formal certification deferred per [BRD](02-brd.md). |

## 3. External Interface Requirements

- **Hardware:** device camera (document capture), biometric sensor (fingerprint/face), local storage/keystore.
- **Software:** Android SMS Provider API (read-only, Android only), OS-level biometric APIs (BiometricPrompt / LocalAuthentication), on-device ML (Google ML Kit / Apple Vision for OCR).
- **Communication:** HTTPS/TLS to Aegis backend (AWS) for auth, sync, backup, notifications (push via FCM/APNs).

## 4. Constraints

- iOS provides no third-party SMS-reading API — FR-PFM-01/02 are Android-only by OS constraint, not design choice.
- Google Play policy on SMS permission use must be re-verified at implementation time (see [PRD §10](03-prd.md)); requirements here assume the "financial transaction tracking" declared-use category remains permitted.
