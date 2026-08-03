# Product Requirements Document (PRD)

Scope of this PRD: **Phase 1 MVP** in full detail (this is what gets built first), with Phase 2+ referenced at a summary level. See [Feature Prioritization](01-feature-prioritization.md) for the full phase breakdown and [SRS](04-srs.md) for formal functional/non-functional requirement IDs.

## 1. Objective

Ship a native-feel Flutter app (Android + iOS) that lets a user, within their first session: grant SMS permission (Android) or add an account manually, see their transactions categorized, store their first document securely behind biometric lock, and set their first bill reminder — all without needing to read a manual.

## 2. Users (summary — full detail in [User Personas](05-user-personas.md))

- Primary: individuals age 22–45, smartphone-native, financially "aware but disorganized" — they want control without spreadsheet-level effort.
- Secondary (Phase 3, Family Mode): a household's designated organizer managing documents/reminders on behalf of a spouse and/or children.

## 3. Module 1 — Personal Finance Manager: Product Requirements

### 3.1 SMS Permission & Parsing (Android)
- On first launch (Android), explain *why* SMS access is requested (transaction detection only, on-device processing, nothing uploaded) before triggering the OS permission dialog — never cold-request without context, both for conversion and Play Store policy compliance.
- If denied, the app remains fully usable via manual entry — SMS is an enhancement, not a gate.
- Parsing runs entirely on-device: a bank-SMS pattern library (sender ID + regex/template per known bank format) extracts amount, direction (credit/debit), merchant/counterparty, account last-4, and balance where present.
- Unrecognized SMS formats are surfaced to the user as "unparsed — add manually?" rather than silently dropped, and (with explicit opt-in) can be anonymously reported to improve the pattern library in a future release.
- iOS: no SMS API exists; the app instead supports forwarding a bank email/SMS export or manual/CSV entry, with UI copy that sets correct expectations rather than implying parity with Android.

### 3.2 Categorization
- MVP: rule-based categorization (merchant/keyword → category mapping, editable by user). AI-based categorization is Phase 2 — see [Feature Prioritization](01-feature-prioritization.md).
- User corrections to a category apply retroactively-optional (ask: "apply to future transactions from this merchant too?") to reduce repeat corrections.

### 3.3 Accounts
- User can add multiple accounts (bank, cash, credit card) manually; SMS-detected transactions are matched to an account by sender/last-4 digits or prompted for assignment on first occurrence from a new source.

### 3.4 Reports & Analytics
- Daily/weekly/monthly/yearly views: total in/out, category breakdown (chart), top merchants, trend vs. previous period.
- Export current report view to PDF or Excel (on-device generation, user shares/saves via OS share sheet).

### 3.5 Budgets
- Per-category monthly budgets; progress bar + push notification at configurable thresholds (e.g. 80%, 100%, over-budget).

### 3.6 Recurring Expense Detection
- Heuristic: same payee + similar amount (±tolerance) recurring at a ~monthly cadence is flagged as "recurring" and offered for subscription tracking / budget auto-inclusion.

### 3.7 Search
- Full-text + filtered (date range, category, account, amount range) search across transactions.

## 4. Module 2 — Personal Digital Vault: Product Requirements

### 4.1 Document Capture
- Camera-based capture with edge detection/crop assist, or import from device gallery/files.
- On-device OCR extracts key fields per document type (e.g., Aadhaar number, name, DOB; PAN number; passport number and expiry; policy number and renewal date).
- Extracted fields are shown to the user for confirmation/edit before saving — OCR is an accelerator, never silently authoritative.

### 4.2 Validation
- Format/checksum validation for document numbers where a public algorithm exists (e.g., Aadhaar's Verhoeff checksum, PAN's alphanumeric pattern). Validation failures are a soft warning ("this doesn't look like a valid PAN — save anyway?"), never a hard block, since OCR misreads happen and users must retain the ability to save an image regardless.

### 4.3 Organization
- Tagging (both system categories per the document list and free-form user tags), full-text search across document names/tags/extracted fields (searching encrypted metadata client-side — see [Security Architecture](14-security-architecture.md) for how search works without breaking zero-knowledge intent).

### 4.4 Expiry Reminders
- Any document type with a natural expiry (Passport, DL, Insurance, Vehicle registration, ID cards where applicable) prompts the user to confirm/set an expiry date at save time; reminders surface on the shared Dashboard and via push notification on a configurable lead time (default 30/7/1 days before).

### 4.5 Security Gating
- Opening the Vault (distinct from opening the app) requires a fresh biometric/PIN check per session-timeout policy — the Vault is treated as a step-up-auth zone even within an already-unlocked app, given its data sensitivity exceeds the PFM module's.

### 4.6 Backup
- Encrypted backup to cloud (AWS), user-controlled (can disable cloud backup and remain local-only, accepting the data-loss-on-device-loss trade-off with a clear warning).

## 5. Module 3 — Bill & Payment Reminder: Product Requirements

### 5.1 Reminder Creation
- Manual creation covering all listed obligation types, with type-specific templates (e.g., "Loan EMI" template prompts for principal/lender/due-day; "Insurance renewal" links optionally to a Vault document).
- Recurring reminders: custom frequency (weekly/monthly/quarterly/annual/custom interval).

### 5.2 Notifications
- Local push notifications at configurable lead times; a due-today and an overdue notification are sent regardless of user-configured lead time (safety net).

### 5.3 Missed-Payment Detection (Should Have, degrades gracefully)
- If a Module 1 transaction is detected matching a reminder's payee/amount pattern near its due date, mark the reminder "paid" automatically (user-correctable); otherwise the reminder simply ages into "overdue" on the dashboard with no false claim of payment status.

### 5.4 Dashboard Surface
- Upcoming (next 7 days), due today, overdue — sorted by urgency, each item deep-links to detail/edit.

## 6. Cross-Module: Dashboard

Single home screen surfacing, per [your spec](00-product-vision.md): total balance, monthly income, monthly expense, savings, upcoming bills, due payments, expiring documents, recent transactions, spending chart. All values computed from on-device data (no server round-trip required to render the dashboard, for both speed and the on-device-first principle).

## 7. Cross-Module: Settings

Theme (dark/light, system-default option), language (English + Hindi at MVP, i18n-ready framework for more), notification preferences (per-category toggle, not just global on/off), backup settings (cloud on/off, last-backup status), import/export data (full data export as encrypted archive — required for GDPR/DPDP data-portability obligations even at MVP), privacy controls (permission review screen, data-deletion request flow).

## 8. Non-Functional Requirements (summary — formal list in [SRS §5](04-srs.md))

- **Security:** encryption at rest and in transit, biometric gating, no plaintext sensitive data leaves the device without explicit user action (see [Security Architecture](14-security-architecture.md)).
- **Performance:** app cold start < 2s on a mid-range device; SMS parsing of a new message occurs within 1s of receipt; dashboard renders from local cache before any network call resolves.
- **Reliability:** offline-first — all core functionality (viewing data, adding transactions/documents/reminders) works with no network connection; sync resolves when connectivity returns.
- **Accessibility:** WCAG 2.1 AA-equivalent mobile accessibility (screen reader labels, minimum touch target size, color-contrast compliance) — non-negotiable for a finance/document app used by all ages.
- **Localization:** all user-facing strings externalized from day one, even though only 2 locales ship at MVP.

## 9. Out of Scope for This PRD

AI features (Phase 2), all 8 add-on modules (Phase 3), Bank Account Aggregator (Phase 4) — each gets its own PRD addendum when its phase begins, building on this document's foundation rather than duplicating it.

## 10. Open Questions to Resolve Before/During Sprint 0

1. Final Play Store SMS-permission policy compliance path (declaration form category, required disclosures) — verify against current policy, not assumed.
2. Exact bank SMS format coverage for MVP launch market(s) — needs a prioritized list of top N banks to build pattern templates for before claiming "automatic detection" in marketing.
3. Legal review of document-checksum validators (ensure no algorithm implies official government verification/authentication, which Aegis is not authorized to provide).
