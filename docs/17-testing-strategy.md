# Testing Strategy

## 1. Guiding Principle

Given a solo founder and a data-sensitivity profile where bugs in auth/encryption/access-control are not just "bugs" but potential breach vectors, testing effort is deliberately **not evenly distributed** — security- and data-integrity-critical paths get disproportionate coverage versus, e.g., theme-switching UI.

## 2. Test Pyramid

| Layer | Scope | Tooling |
|---|---|---|
| Unit tests | Pure logic: SMS pattern parser, OCR field-extraction logic, categorization rules, budget threshold math, encryption/decryption round-trips, recurring-expense heuristic | `flutter_test` (Dart), Jest/Vitest (backend TS) |
| Widget tests | Individual screen rendering/interaction in isolation (e.g., Add Transaction form validation, Field Review screen edit flow) | `flutter_test` widget testing |
| Integration tests (client) | Full flows within the app: onboarding→dashboard, add-transaction→appears-in-report, scan-document→save→retrieve-with-reauth | `integration_test` package (Flutter) |
| Integration tests (backend) | API contract tests against a real (test) RDS instance: sync push/pull round-trip, step-up-auth enforcement, billing webhook handling | Supertest/similar against a Dockerized test DB |
| End-to-end | Critical golden paths on real/emulated devices, both platforms | Flutter integration_test on Firebase Test Lab (device farm) or manual on physical devices given solo-founder budget constraints |
| Security testing | See §4 | Manual + tooling, gated per [Roadmap Sprint 7](16-roadmap.md) |

## 3. Coverage Priorities (highest to lowest)

1. **Encryption/decryption correctness** — any bug here either exposes data or (worse, silently) corrupts/loses it. Property-based testing recommended (e.g., round-trip encrypt→decrypt for random payloads including edge cases: empty strings, max-length fields, unicode).
2. **Access control** — Vault step-up auth enforcement, session timeout, cross-user data isolation (a test that user A's API token can never retrieve user B's data, tested at the API layer directly, not just trusted from client-side UI behavior).
3. **SMS parsing accuracy** — a regression suite of real (anonymized/synthetic) SMS samples per supported bank, run on every change to the pattern library; track precision/recall, not just "does it not crash."
4. **Financial math correctness** — category aggregation, budget math, report totals must be exactly right (integer minor-unit arithmetic, per [Database Schema](10-database-schema.md)) — no floating-point rounding bugs in money math, ever.
5. **Sync/conflict resolution** — multi-device edit scenarios (edit same transaction on two devices while offline, then reconnect both) — this class of bug is the hardest to catch manually and the most likely to cause silent data loss if under-tested.
6. Everything else (UI polish, settings toggles) — standard coverage, not exceptional.

## 4. Security-Specific Testing (feeds the [Roadmap Sprint 7 gate](16-roadmap.md))

- Static analysis: dependency vulnerability scanning (`flutter pub audit`-equivalent tooling, `npm audit`/Snyk for backend) in CI on every PR.
- Dynamic: certificate-pinning bypass attempts, root/jailbreak-detection bypass attempts (accept these can't be made bulletproof — verify graceful degradation, not perfection).
- Authorization fuzzing: attempt every API endpoint with a valid-but-wrong-user token, an expired token, and a missing step-up token where required — automate this as a standing test suite, not a one-time manual check.
- External pentest (Sprint 7) validates what internal testing may miss — budget-permitting, this is the single highest-leverage external testing investment given the data sensitivity.

## 5. Device/OS Coverage

- Minimum: Android (API 26+) on a low/mid-range reference device (per [SRS NFR-PERF-01](04-srs.md)) + a recent flagship; iOS 15+ on the oldest-supported and a recent device.
- Given solo-founder budget, prioritize real-device testing for camera/OCR/biometric flows specifically (emulators are unreliable for these) even if other flows are emulator-tested.

## 6. Beta Testing (Sprint 8)

- Closed beta cohort mapped to personas ([User Personas](05-user-personas.md)): at least one SMS-market Android user, one iOS/security-sensitive user, tested explicitly for the honest gaps flagged elsewhere (iOS manual-entry-only experience, SMS pattern-library coverage gaps).
- Structured feedback capture (not just "any bugs?") — specifically probe: did SMS detection feel accurate/trustworthy, did the recovery-key flow make sense, did Vault re-auth feel like protection or friction.

## 7. Regression Safety Net

- CI runs the full unit + widget + backend integration suite on every PR; merge blocked on failure.
- The SMS-pattern-library regression suite (§3.3) is the one suite that should also run on a schedule (not just on code change) since bank SMS formats can change independent of app code — a silent format change breaking a bank's parsing should be caught proactively via periodic re-validation against saved samples, not discovered via user complaints.

## 8. What's Explicitly Not Tested at MVP (accepted gap, revisit if it becomes a support burden)

- Automated visual-regression testing (screenshot diffing) — valuable but a lower-leverage investment than the above for a solo founder in the MVP window; add later if UI regressions become a recurring issue.
- Load testing beyond the Sprint 7 pass against expected MVP-scale traffic — full-scale load/chaos testing deferred until there's real usage data to model against.
