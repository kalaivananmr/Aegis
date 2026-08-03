# Screen-by-Screen UI Design (Phase 1 MVP)

Design language: clean, trust-inducing, low-cognitive-load. Given the data sensitivity, avoid playful/gamified visual treatments (common in consumer budgeting apps) in favor of a calmer, "bank-adjacent but warmer" tone — this is a deliberate positioning choice reinforcing the security promise from the [Product Vision](00-product-vision.md). Full visual system (color, type, spacing tokens) is a design-phase deliverable beyond this document's scope; this doc specifies structure and content per screen, not pixels.

## Onboarding & Auth

| Screen | Purpose | Key elements | States |
|---|---|---|---|
| Splash | Brand moment, session check | Logo, loading indicator | Cold start only |
| Welcome | First impression, value prop | 3-slide value carousel (Understand / Protect / Remind), Get Started / Log In CTAs | New vs. returning device |
| Sign Up | Account creation | Email, password (strength meter), ToS/Privacy checkbox | Validation errors inline |
| SMS Permission Primer | Set expectations before OS dialog | Plain-language explanation, "on-device only" reassurance, Continue / Not Now | Android only |
| Biometric Setup | Enable fast, secure login | Face/fingerprint prompt, Skip (falls to PIN) | Success / failed / unsupported device |
| PIN Setup | Fallback auth | 6-digit PIN entry + confirm | — |

## Dashboard (Home Tab)

| Screen | Purpose | Key elements | States |
|---|---|---|---|
| Dashboard | Single-glance financial + document status | Balance card, income/expense/savings summary, spending chart (current month), Upcoming Bills card, Due Payments card, Expiring Documents card, Recent Transactions list (5, "see all" link) | Empty state per card (e.g., "No bills yet — add one" with inline CTA) when a module is unused |

## Module 1 — Finance (Tab)

| Screen | Purpose | Key elements | States |
|---|---|---|---|
| Transactions List | Browse/search all transactions | Filter bar (date/category/account/amount), search, grouped-by-date list, FAB "Add" | Empty, loading-more (pagination), unparsed-SMS banner if queue non-empty |
| Unparsed SMS Queue | Recover missed auto-detections | List of unmatched SMS snippets, "Convert to transaction" / "Dismiss" per item | Empty (hidden entirely when zero) |
| Transaction Detail / Edit | View or amend one transaction | Amount, category (editable, triggers "apply to future?" prompt), account, date, note, source badge (SMS/manual), delete | — |
| Add Transaction (Manual) | Fast manual entry | Amount keypad, category picker (recent-first), account picker, date (defaults today), note | Merchant autocomplete from history |
| Accounts | Manage bank/cash/card accounts | List of accounts with running balance, Add Account | Empty (prompts add-first-account) |
| Add/Edit Account | Configure an account | Name, type, SMS-sender association (Android), starting balance | — |
| Reports | Period-based analytics | Period selector (D/W/M/Y), income/expense/net summary, category pie/bar chart, top merchants, Export button | Empty period |
| Budgets | Manage category budgets | List of budgets w/ progress bars, Add Budget | Over-budget items visually flagged |
| Add/Edit Budget | Set a budget | Category, monthly amount, alert thresholds | — |
| Search Results | Cross-transaction search | Query input, filtered result list | No results state |

## Module 2 — Vault (Tab)

| Screen | Purpose | Key elements | States |
|---|---|---|---|
| Vault Re-Auth Gate | Step-up security | Biometric/PIN prompt, cannot be bypassed | Blocking modal on every Vault entry |
| Vault Home | Browse documents by category | Category grid (Identity, Insurance, Vehicle, Financial, Medical, Education, Property, Contacts), recent documents, search bar, FAB "Add Document" | Empty per category |
| Document Type Picker | Choose what to add | Grid of document types (Aadhaar, PAN, Passport, DL, Voter ID, Ration Card, Insurance, Vehicle, Bank, Card, Medical, Education, Property, Contact) | — |
| Scan/Capture | Camera capture with assist | Live camera, auto-edge-detect overlay, capture button, import-from-gallery alt | Processing (OCR running) spinner |
| Field Review & Confirm | Verify OCR extraction before save | Pre-filled fields (editable), validation warning banner if applicable, expiry date field (if applicable), tags input | Manual-entry fallback if OCR fails entirely |
| Document Detail | View a saved document | Full-size image/PDF viewer, extracted fields, tags, expiry countdown (if applicable), access log ("viewed 3 times, last on..."), Share/Export (re-auth required), Delete | — |
| Vault Search Results | Find documents fast | Query input, filtered grid/list | No results state |

## Module 3 — Bills & Reminders (Tab)

| Screen | Purpose | Key elements | States |
|---|---|---|---|
| Reminders List | All obligations at a glance | Grouped: Overdue / Due Soon / Upcoming / Later, per-item due date + amount + auto-matched badge | Empty (prompts add-first-reminder) |
| Reminder Type Picker | Choose obligation type | Grid: Credit Card, EMI, Electricity, Water, Gas, Internet, Recharge, Insurance, School Fees, Rent, Property Tax, Vehicle Insurance, Vehicle Service, Passport Renewal, DL Renewal, Investment, Other | — |
| Add/Edit Reminder | Configure a reminder | Type-specific template fields, amount (optional/estimate), due date/day, recurrence, lead-time notification config, optional link to a Vault document | — |
| Reminder Detail | View/manage one reminder | Due info, payment history (auto-matched transactions), Mark Paid (manual override), Edit, Delete | — |

## Settings (Tab)

| Screen | Purpose | Key elements | States |
|---|---|---|---|
| Settings Home | Entry point to all settings | Profile summary, Theme, Language, Notifications, Backup, Data & Privacy, Security, About | — |
| Notification Settings | Per-category control | Toggles: budget alerts, bill reminders, document expiry, security alerts | — |
| Backup Settings | Cloud backup control | On/off toggle, last-backup timestamp, manual "Backup now," warning copy when off | Backup-in-progress state |
| Data & Privacy | Data rights | Export all data, Permission review list, Delete account, Privacy policy link | Export-in-progress state |
| Security Settings | Auth configuration | Biometric toggle, session timeout slider, change PIN, active-sessions/devices list | — |

## Cross-Cutting

- **Bottom navigation (5 tabs):** Dashboard, Finance, Vault, Bills, Settings — Vault tab icon visually distinct (e.g., a lock motif) to reinforce its step-up-security status before the user even taps in.
- **Global empty states** always include a one-tap path to the relevant "add" action — never a dead end.
- **Global error states** (network failure, sync conflict) are non-blocking banners, never full-screen interruptions, consistent with the offline-first NFR ([SRS NFR-REL-01](04-srs.md)).
