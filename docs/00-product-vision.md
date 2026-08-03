# Product Vision

## 1. Working Name

Naming is not finalized — a trademark/domain/app-store-availability check is required before committing. Proposed directions:

| Name | Rationale | Risk |
|---|---|---|
| **Aegis** (working name used throughout these docs) | Greek for "shield" — maps directly to the dual promise of protecting money (PFM) and protecting documents (Vault). Short, global, pronounceable in every target market. | Common word; likely to collide with existing fintech/security brands — verify availability. |
| Vaultly | Literal, friendly, emphasizes the vault half of the product. | "Vault"-prefixed fintech names are heavily used already. |
| Finlock | Emphasizes finance + security ("lock"). | Sounds narrower than the product actually is (undersells the document vault). |
| Nivara | Sanskrit-adjacent, invented word — highly trademarkable, no collisions likely. | No inherent meaning to a global audience; needs brand investment to build recognition. |

**Recommendation:** run a trademark + app-store-name + domain check on "Aegis" first (highest brand fit); fall back to Nivara if blocked. All deliverables below use **Aegis** as a placeholder.

## 2. Vision Statement

> Aegis is the single trusted place where a person's money and their most important documents live — understood automatically, protected absolutely, and never more than one tap away.

Most people today split this across four or five disconnected tools: a banking app that only shows one account, a notes app or physical folder for IDs and policies, a calendar for bill due dates, and their own memory for everything else. Aegis unifies **financial awareness**, **document security**, and **obligation tracking** into one app, using on-device AI to do the tedious work (reading SMS, categorizing spend, extracting document fields) automatically, so the user's job shrinks from *data entry* to *decision-making*.

## 3. Problem Statement

1. **Financial blindness.** People don't know where their money goes until it's gone. Bank apps show balances, not patterns. Manual expense trackers die within weeks because data entry is tedious.
2. **Document chaos and risk.** Critical documents (ID proofs, policies, certificates) are scattered across phone galleries, email attachments, and physical folders — unencrypted, unsearchable, and vulnerable to loss, theft, or device failure.
3. **Missed obligations.** Bill due dates, EMhistalments, and renewal deadlines (insurance, passport, licence) are tracked, if at all, via fragmented reminders across banking apps, government portals, and memory — leading to late fees, lapsed coverage, and penalty charges.
4. **No single source of truth.** None of the above talk to each other. A user cannot answer "what's my real net worth" or "what's due this week across every obligation I have" without manually cross-referencing multiple apps.

## 4. Product Pillars

| Pillar | Promise |
|---|---|
| **Understand** | Automatically detect and categorize income/expenses from SMS (where available) or manual/import entry, with AI-driven insight — no manual bookkeeping required. |
| **Protect** | Store every sensitive document and credential behind end-to-end encryption, biometric gating, and (where committed) zero-knowledge architecture — safer than a physical folder or unencrypted cloud drive. |
| **Remind** | Never miss a payment, renewal, or expiry — bills, EMIs, subscriptions, and document expiries surface proactively, not just reactively. |
| **Advise** (post-MVP) | Turn raw transaction and document data into plain-language guidance — spending suggestions, savings recommendations, a monthly financial summary, answered through a conversational assistant. |

## 5. Target Market & Positioning

- **Launch scope:** Global from day one, with an acknowledged strength concentration in SMS-alert-heavy banking markets (India, and broader APAC/MEA) where Module 1's primary ingestion method (SMS parsing) is most effective. Markets without prevalent SMS banking alerts (US, UK, EU, etc.) rely on manual entry at launch — see [Feature Prioritization](01-feature-prioritization.md) and [PRD §Risks](03-prd.md) for how this gap is managed and sequenced.
- **Category:** Personal Finance Management (PFM) × Secure Document Vault × Bill/Obligation Tracker — a converged "life admin" app, not a pure budgeting app or pure vault app. The convergence itself is the differentiation: competitors are single-purpose.
- **Business model:** Freemium subscription (see [BRD §Monetization](02-brd.md) for tier detail).

## 6. Competitive Landscape (indicative, not exhaustive)

| Category | Examples | Aegis's edge |
|---|---|---|
| SMS-based expense trackers (India-heavy) | Walnut (defunct), Money View, Fold Money, InstaFin | Aegis adds the vault + reminders modules; on-device AI processing is a stronger privacy story than server-side SMS parsing used by most incumbents. |
| Document vaults | DigiLocker (India, govt-issued docs only), Google/Apple built-in wallet, generic "secure folder" apps | Aegis is issuer-agnostic (stores *any* document, not just government-issued), adds OCR-driven field extraction, expiry reminders, and ties documents to the financial picture (e.g., insurance policy ↔ premium bill reminder). |
| Bill reminder apps | Generic reminder/calendar apps, bank-native bill-pay reminders | Aegis correlates reminders with actual detected transactions (was this EMI actually paid?) instead of a dumb calendar ping. |
| Personal finance + net worth (global) | Mint (defunct), YNAB, Copilot, Monarch | These rely on bank API aggregation (Plaid); Aegis's SMS+manual approach trades some automation depth in non-SMS markets for zero bank-credential-sharing in SMS-heavy markets. |

## 7. Success Metrics (North Star + supporting)

- **North Star:** Weekly Active Users who have both (a) at least one financial account/SMS source connected or ≥5 manual transactions logged, **and** (b) at least one document stored. This dual-engagement metric is the proxy for "Aegis is my trusted daily tool," not just a one-off utility.
- Supporting metrics:
  - Activation: % of signups who complete SMS-permission or first manual transaction within 24 hours.
  - Retention: D7 / D30 / D90 retention.
  - Trust proxy: % of users who store ≥3 documents (indicates trust in the security model).
  - Monetization: Free→Paid conversion rate; MRR; churn.
  - Reliability: SMS categorization accuracy (AI precision/recall against user corrections); reminder delivery success rate.

## 8. Non-Goals (explicitly out of scope for the foreseeable roadmap)

- Aegis is **not** a bank, does not move money, and does not initiate payments (no payment-initiation/UPI-execution in MVP).
- Aegis does **not** aggregate bank data via screen-scraping of banking app credentials — only user-permissioned SMS reading, manual entry, statement import, and (future, region-gated) consented open-banking APIs.
- Aegis does not sell or monetize user data, ever — this is a stated trust commitment, not just a compliance checkbox (see [Security Architecture](14-security-architecture.md)).

## 9. Guiding Principle for Every Trade-off Decision

> When in doubt, choose the option that keeps sensitive data on the user's device and out of any system (including Aegis's own backend) that doesn't strictly need it.

This principle is the tie-breaker used throughout the PRD, SRS, and architecture docs whenever a feature could be implemented either on-device or server-side.
