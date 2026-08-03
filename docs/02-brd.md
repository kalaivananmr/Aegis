# Business Requirements Document (BRD)

## 1. Purpose

Define the business justification, objectives, scope, and success criteria for Aegis prior to product/technical design, so that every downstream decision (PRD, architecture, roadmap) traces back to a business reason.

## 2. Business Objectives

| # | Objective | Measure |
|---|---|---|
| BO-1 | Establish Aegis as a trusted, daily-use financial + document companion | North Star metric (dual-engagement WAU), see [Product Vision §7](00-product-vision.md) |
| BO-2 | Build a sustainable freemium subscription business | Free→Paid conversion ≥3–5% by month 12; positive unit economics by month 18 |
| BO-3 | Win on trust/security as the primary differentiator in a crowded PFM market | Zero reportable security incidents; user-facing security transparency (published security page, incident disclosure policy) |
| BO-4 | Launch and iterate fast as a solo, AI-assisted founder without compromising fintech-grade security | MVP live within 3–4 months; security review gate never skipped (see [Roadmap](16-roadmap.md)) |

## 3. Business Drivers / Opportunity

- Personal finance and document management are currently solved by 4–6 disconnected apps per user (bank app, notes/gallery for documents, calendar/reminders, separate budgeting app). Consolidation is a clear, provable user pain.
- SMS-based automatic transaction capture removes the #1 reason budgeting apps are abandoned (manual data entry fatigue) in markets where it works.
- Rising awareness of data privacy (post major breaches, DPDP Act 2023 in India, GDPR in EU) creates a market opening for a privacy-first (on-device AI, zero-knowledge-where-possible) positioning against incumbents that are server-processing-heavy.

## 4. Scope

### 4.1 In Scope (see [Feature Prioritization](01-feature-prioritization.md) for phase detail)
- Native-feel mobile apps (Android + iOS) built on Flutter with native plugins for SMS/biometrics/on-device ML
- Three core modules: Personal Finance Manager, Digital Vault, Bill & Payment Reminder
- AI layer (Phase 2): categorization, insights, chatbot, fraud signals
- Eight add-on modules (Phase 3+): Asset Tracker, Warranty Manager, Password Vault, Family Mode, Emergency Kit, Goal Planner, Tax Center, Bank Account Aggregator
- Custom backend on AWS (auth, sync, encrypted backup, AI services, notifications)
- Freemium subscription commerce (in-app purchase / subscription billing via App Store/Play Store)

### 4.2 Out of Scope (all phases, unless revisited — see [Future Enhancements](19-future-enhancements.md))
- Payment initiation / money movement of any kind (Aegis is read-only/advisory on finances, never a payment rail)
- Screen-scraping of banking credentials
- Web/desktop apps at launch (mobile-only through Phase 4)
- Prescriptive, licensed investment/financial advice (until dedicated regulatory review)

## 5. Stakeholders

| Stakeholder | Role/Interest |
|---|---|
| Founder (you) | Product owner, sole engineer/PM at launch, ultimate decision-maker |
| End users — Free tier | Core usage base, funnel into paid tier, word-of-mouth growth engine |
| End users — Paid tier | Primary revenue source; expect premium reliability and support |
| App Store / Play Store (Apple, Google) | Platform gatekeepers — app review policies (esp. around SMS permission (Play Store's Sensitive Permissions policy), financial data handling, subscription billing rules) directly constrain what's shippable |
| Future: Cloud/AI vendors (AWS, on-device ML frameworks) | Infrastructure dependency |
| Future: Regulators (India: RBI/DPDP Board; EU: GDPR authorities; other markets as expanded) | Compliance obligations, especially once handling financial + biometric + government-ID data at scale |
| Future: Investors (if fundraising) | Expect a credible roadmap, defensible security posture, and a clear path to monetization |

## 6. Monetization Model

Freemium subscription, per [your decision](00-product-vision.md).

| Tier | Illustrative scope (finalize pricing via market testing, not fixed here) |
|---|---|
| **Free** | Core PFM (single bank/SMS source, manual entry, basic reports), Vault with a capped document count (e.g. 5 documents), Bill Reminders (capped active reminders), local-only backup |
| **Plus (paid, individual)** | Unlimited accounts/documents/reminders, AI features (Phase 2+), cloud encrypted backup, export tools, Password Vault, Asset Tracker |
| **Family (paid, higher tier)** | Everything in Plus + Family Mode (shared vault/reminders for spouse/children), Emergency Kit, Tax Center |

Pricing figures are deliberately not fixed here — set via competitor benchmarking (regional PFM/vault app pricing) and willingness-to-pay testing before Phase 1 launch pricing is locked; revisit at each phase.

## 7. Assumptions

1. Users are willing to grant SMS-read permission in exchange for automatic transaction detection — this is the single biggest activation-risk assumption and should be validated with a small beta before broad marketing spend.
2. A solo founder using AI-assisted development (Claude Code) can deliver fintech-grade security correctly within the 3–4 month MVP window — mitigated by treating the security architecture review as a hard gate, not a nice-to-have (see [Roadmap](16-roadmap.md)).
3. Flutter + native plugin bridging is sufficient for SMS/biometric/ML requirements without needing a full native rewrite — validated early in Sprint 0 with spike tests (see Roadmap).
4. App Store/Play Store policies permit SMS-permission-based financial apps (Play Store historically restricts SMS permission to a narrow allowed-use list including "SMS-based transaction tracking" — this must be re-verified against current Google Play policy immediately before Phase 1 store submission, as policy changes are frequent and non-compliance blocks launch entirely).

## 8. Constraints

- Solo founder — no parallel workstreams; all estimates in the Roadmap assume single-threaded execution with AI-assisted acceleration.
- Bootstrapped budget — infra choices (custom AWS backend) must be cost-monitored from day one; avoid premature scaling spend.
- iOS SMS-reading is an OS-level impossibility, not a product choice — must be designed around, not worked around.
- Storing government ID numbers, card data, and passwords creates the highest-sensitivity data-handling obligations in the product; there is no scope in which security work is optional.

## 9. Risks (business-level; see [PRD](03-prd.md) and [Security Architecture](14-security-architecture.md) for product/technical risk detail)

| Risk | Impact | Mitigation |
|---|---|---|
| Google Play rejects or restricts the SMS-permission use case | High — kills the flagship ingestion method on Android | Review Play Store's Permissions declaration form/policy before Sprint 1; design manual-entry as a fully first-class path, not a degraded fallback, so rejection doesn't sink the product |
| Data breach of government ID / financial data | Severe — legal, reputational, existential for a trust-based product | Security-first MVP scope (already decided), encryption architecture reviewed before any real user data is stored, incident response plan drafted pre-launch |
| Solo founder bandwidth/burnout given 3–4 month aggressive timeline across full-stack + security + compliance | High — timeline slippage or quality shortcuts | Roadmap sequences ruthlessly (security and core loop first, polish later); explicit "don't build" list per phase |
| Low SMS-permission opt-in rate suppresses the core value prop | Medium-High | Manual entry must be genuinely fast/pleasant (not an afterthought UX), so the app has standalone value even without SMS access |
