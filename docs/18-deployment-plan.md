# Deployment Plan

## 1. Environments

| Environment | Purpose | Infra |
|---|---|---|
| **Local** | Solo-dev iteration | Local emulators/simulators, Dockerized Postgres, LocalStack (optional, for AWS service mocking) |
| **Dev/Staging** | Integration testing, beta builds | Scaled-down mirror of production on AWS (single small Fargate task, small RDS instance), separate AWS account or strictly namespaced resources within one account |
| **Production** | Live users | Full AWS setup per [System Architecture](13-system-architecture.md) |

Recommendation: **separate AWS accounts** for staging vs. production from day one (AWS Organizations, even for a solo founder) — prevents an accidental staging-script-run from touching production data, cheap insurance relative to the cost of getting it wrong once real user data exists.

## 2. Backend Deployment Pipeline

```mermaid
flowchart LR
    PR[Pull Request] --> CI[GitHub Actions: lint, test, security scan]
    CI -->|pass| MergeMain[Merge to main]
    MergeMain --> BuildImage[Build Docker image, push to ECR]
    BuildImage --> DeployStaging[Auto-deploy to Staging Fargate]
    DeployStaging --> SmokeTest[Automated smoke tests]
    SmokeTest -->|pass, manual approval| DeployProd[Deploy to Production Fargate]
    DeployProd --> Migrate[Run DB migrations - see rollout notes]
```

- **Database migrations:** always additive/backward-compatible within a single deploy (add columns nullable, expand-then-contract pattern for renames) — a solo founder cannot afford a migration that requires simultaneous client+server version coordination given app-store review lag on the client side.
- **Deployment strategy:** rolling deploy on Fargate (not blue/green at MVP scale — added complexity not yet justified); health-check-gated so a bad deploy doesn't fully replace healthy tasks before failing its health check.
- **Rollback:** re-deploy previous known-good image tag; migrations must therefore be forward-only-safe (never a destructive down-migration relied upon for rollback).

## 3. Mobile App Release Pipeline

```mermaid
flowchart LR
    Merge[Merge to main] --> BuildApp[CI: flutter build appbundle/ipa]
    BuildApp --> InternalTrack[Play Console Internal Testing /\nTestFlight Internal]
    InternalTrack --> ClosedBeta[Play Closed Testing /\nTestFlight External Beta]
    ClosedBeta -->|feedback loop, Sprint 8| Fixes[Fix & re-release to beta]
    Fixes --> ProdSubmit[Submit for Store Review]
    ProdSubmit --> StagedRollout[Staged rollout: 5% -> 20% -> 50% -> 100%]
```

- **Android:** Play Console App Bundle (.aab), staged rollout percentages used to catch crash-rate regressions before full exposure — critical given a solo founder has limited capacity to firefight a bad 100% rollout.
- **iOS:** App Store Connect, TestFlight for beta, standard review (expect 1–3 days review time, longer if flagged for manual review given the sensitive-data/financial-permissions nature of the app — budget schedule slack for this explicitly, it's a common surprise for fintech-adjacent apps).
- **Code signing/secrets:** managed via CI secrets (GitHub Actions encrypted secrets or a dedicated secrets manager), never committed; Android signing key backed up securely outside the dev machine (losing it permanently blocks future updates to the same app listing — this is a one-way door, treat backup as mandatory pre-launch).

## 4. Store Submission Requirements Checklist (both platforms)

- Privacy policy URL (live, matching actual data practices in [Security Architecture §6](14-security-architecture.md) — not generic boilerplate, given both stores now scrutinize this against actual app behavior)
- Data safety / privacy nutrition label disclosures (Play Store Data Safety section, Apple Privacy Nutrition Label) — must accurately reflect SMS access, biometric data handling (note: only the pass/fail assertion is used, not raw biometric data — say so), document/financial data storage
- Play Store: explicit justification for the SMS/Call Log permission group via the Permissions Declaration Form, referencing the "transaction tracking" or equivalent approved use case — **verify current policy wording immediately before submission**, this has historically been an evolving/restrictive policy area
- Age rating, export compliance (encryption export declaration — required by Apple for any app using encryption, which Aegis does; typically a simple self-classification but must not be skipped)
- Subscription/IAP configuration matching the tiers in [BRD §6](02-brd.md)

## 5. Post-Launch Operations

- **Monitoring:** CloudWatch alarms (error rate, latency, DB connection saturation) wired to a notification channel (email/SMS/Slack) the founder actually monitors — no value in an alarm nobody sees.
- **On-call reality check:** a solo founder is the entire on-call rotation; keep the alerting signal-to-noise high (alarm only on things that need same-day action) to avoid alert fatigue undermining the incident-response plan from [Security Architecture §8](14-security-architecture.md).
- **Backups:** RDS automated daily snapshots + point-in-time recovery enabled from day one; periodically (quarterly, calendar-reminder-worthy — ironically, exactly the kind of thing Aegis itself would remind you about) test an actual restore, not just confirm backups exist.
- **Cost monitoring:** AWS Budgets alert at defined thresholds — bootstrapped-budget constraint means a runaway cost (e.g., an inefficient query hammering RDS, or unbounded S3 storage growth) needs to surface fast, not at month-end billing.

## 6. Release Cadence (post-MVP)

- Backend: continuous deployment on merge to main (post smoke-test gate), since backend changes don't face app-store review lag.
- Mobile client: aim for a ~2–4 week release cadence post-launch, batching fixes/features to respect review turnaround time and avoid update fatigue for users; critical security fixes get an expedited-review request to the stores when genuinely warranted (both platforms offer this for legitimate security issues — don't overuse it).
