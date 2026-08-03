# Development Roadmap & Sprint Planning

Assumptions: solo founder, AI-assisted development (Claude Code), 2-week sprints, ~full-time effort, targeting MVP store submission by end of Sprint 8 (Month ~4). This is aggressive — treat sprint scope as a ceiling to protect, not a floor to exceed; if a sprint slips, cut scope from the *next* sprint's nice-to-haves rather than compressing the security-gate sprint.

## Sprint 0 (Weeks 1–2): Foundations & Risk Spikes

Goal: retire the biggest unknowns before committing to the full build.

- Terraform skeleton for AWS (VPC, RDS, S3, Cognito, Fargate service shell, CI/CD pipeline to a "hello world" deploy)
- Flutter project scaffold, Riverpod + go_router + Drift wired up
- **Spike (time-boxed, 2–3 days): native SMS-reading plugin on Android** — prove the platform channel pattern works end-to-end before building the full parser on top of it
- **Spike: OCR pipeline** (ML Kit + Vision) on a handful of real (test) document photos — validate field-extraction feasibility per document type before committing to the full Field Review UI
- Finalize the [Security Architecture](14-security-architecture.md) key-hierarchy decisions concretely enough to implement (this doc is the design; Sprint 0 is where open questions in it get closed)
- Verify current Google Play policy on the SMS-permission declared-use category ([PRD §10](03-prd.md) open question) — do this now, not later; it can invalidate the MVP's core mechanic if restricted
- **Exit criteria:** SMS spike delivers a raw message to Dart; OCR spike extracts text from ≥1 real document type; infra deploys a trivial endpoint end-to-end; SMS-permission policy confirmed viable.

## Sprint 1 (Weeks 3–4): Auth, Encryption Core, App Shell

- Signup/login (email+password via Cognito, Apple/Google Sign-In)
- Master Key derivation + OS Keystore/Keychain integration (the real thing, not a stub — this underpins every later module)
- Biometric/PIN unlock flow, session timeout
- Recovery-key generation + confirmation flow ([Security Architecture §4](14-security-architecture.md))
- Bottom-tab app shell, empty-state Dashboard
- **Exit criteria:** a new user can sign up, see their recovery phrase, set biometric unlock, and land on an (empty) dashboard, fully offline-capable.

## Sprint 2 (Weeks 5–6): Module 1 — Core PFM (Manual Path First)

Manual entry ships before SMS parsing deliberately — it's the ingestion path that works on both platforms and validates the whole transaction/category/account data model before the SMS complexity layers on top.

- Accounts CRUD, manual transaction entry, categories (system defaults + custom), transaction list/search/filter
- Local encryption of transaction data wired to the Sprint 1 key hierarchy
- **Exit criteria:** full manual PFM loop works offline, encrypted locally, on both platforms.

## Sprint 3 (Weeks 7–8): Module 1 — SMS Parsing, Reports, Budgets

- SMS permission primer + read integration (Android), bank-pattern-library parser, unparsed-SMS queue
- Reports (D/W/M/Y aggregates, charts), PDF/Excel export
- Budgets + threshold alerts
- Recurring-expense detection heuristic
- **Exit criteria:** Android SMS auto-detection works for the top N target-market banks (define N concretely in Sprint 0/1 planning, e.g., top 10 India banks); reports and budgets fully functional on both platforms.

## Sprint 4 (Weeks 9–10): Module 2 — Vault Core

- Document capture (camera + gallery import), OCR field extraction, Field Review & Confirm screen
- Per-document encryption (DEK generation, S3 upload via signed URL)
- Document type browsing, tagging, search (blind-index implementation per [Security Architecture §2.3](14-security-architecture.md))
- Vault step-up re-auth gate
- **Exit criteria:** a document can be scanned, confirmed, saved encrypted, retrieved, and found via search, with step-up auth enforced both client- and server-side.

## Sprint 5 (Weeks 11–12): Module 2 — Vault Completion + Module 3 — Bills

- Expiry date tracking + reminders, document access log (FR-VAULT-10), cloud backup toggle
- Bills & Reminders module: type templates, recurrence, notifications, auto-match-to-transaction heuristic
- Dashboard fully wired (all 9 cards live from real local data)
- **Exit criteria:** all three modules functionally complete per [SRS](04-srs.md) FR list; Dashboard reflects real cross-module data.

## Sprint 6 (Weeks 13–14): Sync, Backup, Settings, Polish

- Full sync engine (`/sync/push`/`/sync/pull`), multi-device key handoff flow
- Settings: theme, language (en/hi), notification prefs, backup settings, data export, permission review, delete-account flow
- Subscription/billing integration (Play Billing/StoreKit + receipt validation), free/paid tier gating
- Accessibility pass (screen reader labels, contrast, touch targets — [SRS NFR-A11Y-01](04-srs.md))
- **Exit criteria:** a second device can be added and synced correctly; billing purchase flow works in sandbox mode; accessibility audit passes on core screens.

## Sprint 7 (Weeks 15–16): Security Gate + Hardening — DO NOT SKIP OR COMPRESS

This sprint is a **hard gate**, not ordinary feature work — see [Security Architecture §7](14-security-architecture.md).

- Full manual security review of all auth/encryption/access-control code paths
- Certificate pinning, root/jailbreak detection (graceful degrade), screenshot-blocking on sensitive screens, dependency vulnerability scan
- External/paid pentest scoped and executed if budget allows at this stage (or scheduled immediately post-launch if not — but scheduled, not skipped)
- Incident response plan drafted and stored somewhere durable outside the codebase
- Load/performance testing against [SRS NFR-PERF](04-srs.md) targets
- **Exit criteria:** no critical/high findings open; incident response plan exists; performance targets met on the reference device profile.

## Sprint 8 (Weeks 17–18, buffer built in beyond the "3–4 month" nominal target): Closed Beta → Store Submission

- Closed beta with a small real-user group (prioritize your personas: at least one Priya-like Android/SMS-market tester, one Arjun-like iOS/security-sensitive tester)
- Bug fixes from beta feedback, App Store/Play Store listing assets, privacy-nutrition-label disclosures (both stores now require detailed data-collection disclosures — complete these accurately against the actual data flows in [System Architecture](13-system-architecture.md), not generic boilerplate)
- Store submission
- **Exit criteria:** apps submitted; no beta-surfaced critical/high bugs open.

## Post-MVP Cadence

Once Phase 1 ships, move to the phase structure in [Feature Prioritization](01-feature-prioritization.md): Phase 2 (AI layer) and Phase 3 (add-on modules) each deserve their own PRD addendum and sprint plan at that time, informed by real MVP usage data rather than planned speculatively now.

## Roadmap Risk Notes

- **Weeks 3–14 (Sprints 1–6) is 12 weeks of continuous full-module delivery with no slack** — if any single sprint slips by more than ~3–4 days, don't silently absorb it into Sprint 7 (the security gate); instead cut a Should-Have item (e.g., defer Excel export to post-launch, keep PDF only) rather than compressing security work.
- The 3–4 month target you set is achievable for the *core loop*; the plan above already runs to ~18 weeks including the beta/submission buffer — communicate this honestly to yourself (and any future stakeholders) as "~4–4.5 months to store submission, 3–4 months to feature-complete build," rather than treating store approval as instantaneous.
