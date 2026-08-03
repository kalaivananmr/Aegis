# Feature Prioritization — MVP vs Future

Prioritization method: **MoSCoW within a phased release plan.** Each phase is a shippable, independently valuable release — not an internal milestone. Phase 1 (MVP) is scoped for a solo, AI-assisted founder to realistically ship in 3–4 months (see [Roadmap](16-roadmap.md) for sprint-level breakdown).

## Phase 1 — MVP (Target: Month 3–4)

Goal: prove the core "understand + protect + remind" loop end-to-end, natively, securely, without AI or add-on modules.

### Module 1 — Personal Finance Manager (Must Have)
- SMS read permission flow + on-device SMS parsing (Android only — iOS has no SMS API; iOS launches with manual/import entry as primary, see risk note below)
- Rule-based credit/debit detection and parsing (regex/pattern library per bank, on-device)
- Rule-based (not AI) expense categorization with user-correctable categories — AI categorization is Phase 2
- Manual transaction entry (all platforms)
- Multiple bank/account support (manual account setup, tagged per SMS sender or manual account)
- Transaction search and filtering
- Daily / weekly / monthly / yearly reports (on-device aggregation)
- Basic spending analytics (category breakdown, trend charts)
- Budget creation (per category, monthly)
- Budget alerts (threshold-crossing local notifications)
- Export reports (PDF/Excel)
- Recurring expense detection (pattern-based, e.g. same payee/amount monthly)

### Module 2 — Personal Digital Vault (Must Have)
- Secure encrypted storage for all listed document types (Aadhaar, PAN, Passport, DL, Voter ID, Ration Card, Insurance, Vehicle docs, Bank details, Cards, Medical records, Educational certificates, Property docs, Contacts)
- OCR-based document scanning and field extraction (on-device ML Kit / Vision framework)
- Document number format validation (Aadhaar checksum, PAN format, etc. — India-specific validators at launch; extensible validator registry for other markets)
- Document tagging and categorization
- Document search
- Expiry date tracking + reminders
- Biometric authentication gate (Face/Touch ID, Android biometric)
- Cloud backup (encrypted)

### Module 3 — Bill & Payment Reminder (Must Have)
- Manual bill/reminder creation covering all listed obligation types
- Recurring reminders (custom frequency)
- Push notifications
- Missed-payment flagging (cross-referenced against Module 1 transactions where a matching debit is detected — "Should Have", degrades gracefully to a dumb reminder if no match)
- Dashboard: upcoming payments, due-soon, overdue

### Security (Must Have — non-negotiable for MVP, not deferred)
- PIN + biometric (fingerprint/Face ID) app lock
- End-to-end encryption for documents and sensitive financial data at rest and in transit
- Secure encrypted backup
- Device-bound authentication (no shared session across devices without re-auth)
- Session/inactivity timeout

### Dashboard (Must Have)
- Total balance, monthly income/expense, savings, upcoming bills, due payments, expiring documents, recent transactions, spending chart — all listed dashboard items are MVP, they're cheap once the underlying modules exist.

### Settings (Must Have)
- Theme (dark/light), notification settings, backup settings, import/export data, privacy controls. Language: MVP ships English + Hindi (aligned to SMS-parsing strength market); full i18n framework in place from day one even if only 2 locales are populated.

### Explicit MVP Non-Goals (deferred, see Phase 2/3 below)
- No AI features of any kind (categorization is rule-based in MVP)
- No add-on modules (Asset Tracker, Warranty Manager, Password Vault, Family Mode, Emergency Kit, Goal Planner, Tax Center, Bank Aggregator)
- No investment tracking, no net worth dashboard (needs Asset Tracker first)
- No calendar app integration (native reminders only)

**Key MVP risk, called out explicitly:** SMS parsing (the flagship, lowest-friction ingestion method) is Android-only and works best where banks send structured SMS alerts (India-strength). iOS and non-SMS markets get manual entry + statement import only at MVP. This is a known, accepted gap per your Phase 1 decision — Phase 2/3 evaluates open-banking API integration to close it for those markets. Do not market "automatic transaction detection" as a global-parity feature until this is closed.

## Phase 2 — AI Layer (Target: Month 5–7)

Goal: layer AI onto the proven core, on-device first per the privacy commitment.

- **Must Have:** AI-based expense categorization (on-device model, replaces/augments rule-based engine), AI spending suggestions, monthly financial summary (AI-generated, on-device or opt-in cloud)
- **Should Have:** AI savings recommendations, cash flow analysis, AI fraud-signal detection from SMS patterns (on-device heuristics + opt-in cloud model)
- **Could Have:** AI chatbot for finance questions (opt-in cloud LLM, data-minimized), AI document assistant (auto-suggest tags/expiry from OCR)
- **Won't Have (this phase):** Full "AI financial advisor" with prescriptive investment advice — regulatory sensitivity (investment advice licensing varies by country) means this needs its own compliance review before scoping, see [Future Enhancements](19-future-enhancements.md)

## Phase 3 — High-Value Add-on Modules (Target: Month 8–11)

Prioritized by (a) how directly they extend the core vault/finance loop and (b) monetization pull for paid tiers.

- **Must Have:** Net worth dashboard (needs Asset Tracker to be meaningful) + **Asset Tracker** (gold, mutual funds, stocks, FDs, EPF, PPF, NPS, real estate — manual entry + CSV import at first; live price feeds for MF/stocks as a fast-follow)
- **Must Have:** **Password Vault** (high user demand, natural extension of the encrypted vault, strong paid-tier driver)
- **Should Have:** **Warranty & Service Manager** (purchase invoice storage + expiry reminders — reuses Vault's OCR/storage primitives almost entirely)
- **Should Have:** **Family Mode** (shared/delegated access to documents & reminders for spouse/children — significant access-control and encryption-key-sharing design work, see [Security Architecture](14-security-architecture.md))
- **Could Have:** **Emergency Kit** (emergency contacts, blood group, insurance, medical info — small feature, high perceived value, good for word-of-mouth/virality)
- **Could Have:** **Goal Planner** (house/car/vacation savings goals — extends existing Budget/Savings Goals data model)
- **Could Have:** **Tax Center** (Form 16, investment proof storage, tax reminders — India-specific at first; structure generically for other tax regimes later)

## Phase 4 — Ecosystem & Expansion (Target: Month 12+)

- **Bank Account Aggregator** (India: RBI Account Aggregator framework integration; other markets: Plaid/TrueLayer-style open banking) — biggest single lever to close the non-India ingestion gap flagged in Phase 1
- Investment tracking depth (live brokerage integration, not just manual/CSV)
- Full AI financial advisor (post regulatory review)
- Additional locales/currencies/document-type validators for new-market expansion
- Calendar app (Google/Apple Calendar) two-way integration
- Web companion app (read-only or full) — evaluate demand first

## Prioritization Rationale Summary

| Decision | Why |
|---|---|
| Security is Phase 1, not "hardened later" | Storing Aadhaar/PAN/cards/passwords with weak security is a trust-destroying, possibly legally negligent launch decision. Cannot be retrofitted credibly after a breach. |
| AI deferred to Phase 2 | You explicitly chose an MVP with no AI/add-ons; AI also has the highest engineering-uncertainty-to-value ratio for a solo founder in month 1–4 — ship the deterministic core first, layer AI once there's a real usage signal to tune it against. |
| Password Vault promoted ahead of Family Mode/Tax Center | Smallest incremental build (reuses vault encryption entirely), highest standalone competitive pull (people already look for password managers), strong upsell lever. |
| Bank Account Aggregator pushed to Phase 4 | Highest integration/compliance complexity (RBI AA licensing considerations, Plaid contracts/cost) — not viable for a solo founder pre-revenue; MVP's SMS+manual approach is the pragmatic bridge until there's budget for this. |
