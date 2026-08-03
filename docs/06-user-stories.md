# User Stories with Acceptance Criteria

Format: `US-<module>-<n>` maps to one or more [SRS](04-srs.md) FR IDs. Written as `As a <persona>, I want <capability>, so that <benefit>` with Given/When/Then acceptance criteria. This is the Phase 1 MVP story set — Phase 2+ stories are added when those PRD addenda are written.

## Onboarding & Auth

### US-AUTH-1 (→ FR-AUTH-01, FR-AUTH-02, FR-AUTH-03)
As a new user, I want to create an account and secure it with biometrics, so that my data is protected without needing to remember a complex password every time.
- **Given** I've just installed the app, **when** I complete signup with email + password, **then** I'm prompted to enable biometric login before reaching the dashboard.
- **Given** biometric login is enabled, **when** I reopen the app, **then** I'm prompted for Face ID/fingerprint instead of a password.
- **Given** biometric auth fails 3 times or is unavailable, **when** I retry, **then** I'm offered PIN fallback.

### US-AUTH-2 (→ FR-AUTH-04)
As Arjun (security-sensitive persona), I want the app to lock itself after a period of inactivity, so that someone picking up my unlocked phone can't see my finances.
- **Given** the app is backgrounded for longer than my configured timeout (default 5 min), **when** I return to it, **then** I must re-authenticate before seeing any data.
- **Given** I change the timeout in Settings, **when** I background and return within the new threshold, **then** no re-auth is required.

## Module 1 — Personal Finance Manager

### US-PFM-1 (→ FR-PFM-01, FR-PFM-02)
As Priya, I want the app to automatically detect my bank transactions from SMS, so that I don't have to manually log every expense.
- **Given** I'm on Android and haven't yet granted SMS permission, **when** I reach the PFM setup step, **then** I see an explanation screen describing exactly what will and won't happen with my SMS data before the OS permission dialog appears.
- **Given** I grant SMS permission, **when** a new transactional SMS arrives from a recognized bank sender, **then** a corresponding transaction appears in my transaction list within 1 second, correctly split into amount/direction/counterparty.
- **Given** an SMS doesn't match any known bank pattern, **when** it's received, **then** it appears in an "unparsed" queue for me to convert to a manual transaction or dismiss — it is never silently discarded.

### US-PFM-2 (→ FR-PFM-03, FR-PFM-04)
As Arjun (iOS user), I want to add transactions manually with minimal friction, so that the app is still useful even without SMS access.
- **Given** I'm on iOS or have declined SMS permission, **when** I tap "Add Transaction," **then** I can complete entry (amount, category, account, date) in 3 taps or fewer for a repeat merchant (pre-filled from history).
- **Given** I've added a manual transaction, **when** I view my transaction list, **then** it's indistinguishable in treatment from an SMS-detected one (no second-class UI).

### US-PFM-3 (→ FR-PFM-06)
As Priya, I want transactions to be categorized automatically, so that my reports are meaningful without extra work.
- **Given** a transaction's merchant matches an existing category rule, **when** it's created (SMS or manual), **then** it's auto-assigned that category.
- **Given** I change a transaction's category, **when** I'm prompted "apply to future transactions from this merchant?" and I confirm, **then** subsequent transactions from that merchant use the new category.

### US-PFM-4 (→ FR-PFM-07, FR-PFM-08)
As a user, I want to see spending reports by period and export them, so that I can review my finances or share them (e.g., with an accountant).
- **Given** I have transactions across multiple months, **when** I open Reports and select "Monthly," **then** I see income, expense, net, and a category breakdown chart for the selected month, with prev/next month navigation.
- **Given** I'm viewing any report, **when** I tap Export, **then** I can generate a PDF or Excel file matching the on-screen data and share/save it via the OS share sheet.

### US-PFM-5 (→ FR-PFM-09)
As a user, I want to set a budget per category and get warned before I overspend, so that I can course-correct in time.
- **Given** I've set a ₹5,000 monthly budget for "Dining," **when** my dining spend reaches 80% of that budget, **then** I receive a push notification, and again at 100% and if I go over.

## Module 2 — Personal Digital Vault

### US-VAULT-1 (→ FR-VAULT-01, FR-VAULT-02, FR-VAULT-03)
As Priya, I want to scan my Aadhaar card and have its details auto-extracted, so that I don't have to type them in manually.
- **Given** I select "Add Document → Aadhaar," **when** I capture a photo with the in-app scanner, **then** the app auto-crops to the document edges and runs OCR, pre-filling the Aadhaar number, name, and DOB fields for my confirmation.
- **Given** the extracted Aadhaar number fails checksum validation, **when** I review the pre-filled form, **then** I see a non-blocking warning ("this doesn't look valid — check and correct") but can still save as-is if I choose.

### US-VAULT-2 (→ FR-VAULT-04, FR-VAULT-07)
As Arjun, I want every document encrypted and gated behind a fresh biometric check, so that even if my phone is unlocked, my documents aren't casually browsable.
- **Given** my app session is already unlocked, **when** I navigate into the Vault module, **then** I'm required to re-authenticate with biometrics/PIN regardless of how recently I last did so in the outer app.
- **Given** a document is saved, **when** I inspect it via any means outside the app (e.g., file system, backup export), **then** its content is unreadable without the app's decryption key.

### US-VAULT-3 (→ FR-VAULT-05)
As Priya, I want to search my documents by name, tag, or type, so that I can find "that PAN card photo" instantly instead of scrolling a camera roll.
- **Given** I've saved a document tagged "PAN," **when** I search "PAN" in the Vault search bar, **then** it appears in results within 1 second, ranked above unrelated documents.

### US-VAULT-4 (→ FR-VAULT-06)
As a user, I want to be reminded before my passport or insurance expires, so that I never face a lapsed-document emergency.
- **Given** I save a Passport document with an expiry date 45 days out, **when** the reminder lead time (default 30 days) is crossed, **then** I receive a push notification and see it flagged on the Dashboard's "Expiring Documents" card.

## Module 3 — Bill & Payment Reminder

### US-BILL-1 (→ FR-BILL-01, FR-BILL-02)
As Meena-in-waiting (single-user Phase 1 version), I want to set up a recurring reminder for my loan EMI, so that I never miss a due date.
- **Given** I choose "Add Reminder → Loan EMI," **when** I fill in lender, amount, due day-of-month, **then** a recurring monthly reminder is created without needing to re-enter it each month.

### US-BILL-2 (→ FR-BILL-03)
As a user, I want to be notified before and on the day a bill is due, so that I have time to act.
- **Given** a reminder's lead time is set to 3 days, **when** that threshold and the due date itself are reached, **then** I receive a push notification each time, plus an overdue notification if it's not marked paid by the day after due.

### US-BILL-3 (→ FR-BILL-04)
As Priya, I want the app to notice when I've actually paid a bill (via a matching transaction), so that I don't have to manually dismiss every reminder.
- **Given** I have a reminder for "Electricity Bill, ~₹1,200, due the 5th," **when** a transaction matching that payee and a similar amount is detected within a few days of the due date, **then** the reminder is auto-marked paid, with a visible "auto-matched, tap to undo" affordance.

## Dashboard

### US-DASH-1 (→ FR-DASH-01)
As any user, I want a single screen that summarizes my financial and document status, so that I don't have to dig through multiple tabs to know what needs my attention.
- **Given** I open the app with an active session, **when** the Dashboard loads, **then** I see total balance, monthly income/expense, savings, upcoming bills, due payments, expiring documents, recent transactions, and a spending chart, all rendered from local cache with no visible loading spinner blocking the initial paint.

## Settings & Data Rights

### US-SET-1 (→ FR-SET-05, FR-SET-06)
As Arjun, I want to export all my data and understand exactly what permissions the app holds, so that I retain control and can leave without losing my information.
- **Given** I go to Settings → Privacy, **when** I request a full data export, **then** I receive an encrypted archive containing all my transactions, documents, and reminders in a portable format, decryptable with my credentials.
- **Given** I open Settings → Permissions, **when** I view the list, **then** every OS permission the app currently holds is listed with a plain-language reason and a direct link to revoke it via OS settings.
