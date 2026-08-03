# Aegis — Product & Engineering Documentation

*(Aegis is a working name pending trademark/availability check — see [Product Vision](00-product-vision.md).)*

A personal financial assistant and digital document vault for Android and iOS. This folder is the single source of truth for product, design, architecture, and delivery planning, seeded before any code is written and intended to evolve alongside the build — see [Roadmap](16-roadmap.md) for how these documents feed a 3–4 month solo, AI-assisted MVP build.

## How to Read This

Read in order for a first pass; use as reference thereafter. Each phase beyond MVP (Phase 2 AI, Phase 3 add-ons, Phase 4 ecosystem — see [Feature Prioritization](01-feature-prioritization.md)) should get its own PRD/SRS addendum built on this foundation rather than a rewrite.

## Strategy & Requirements

1. [Product Vision](00-product-vision.md) — why Aegis exists, who it's for, what winning looks like
2. [Feature Prioritization](01-feature-prioritization.md) — MVP vs. Phase 2/3/4, with rationale
3. [Business Requirements Document](02-brd.md) — business case, stakeholders, monetization, risks
4. [Product Requirements Document](03-prd.md) — MVP product spec, module-by-module
5. [Software Requirements Specification](04-srs.md) — formal functional/non-functional requirements (FR-*/NFR-* IDs referenced throughout the rest of this docset)

## Users & Design

6. [User Personas](05-user-personas.md)
7. [User Stories with Acceptance Criteria](06-user-stories.md)
8. [Screen-by-Screen UI Design](07-ui-screens.md)
9. [Navigation Flow](08-navigation-flow.md)
10. [Low-Fidelity Wireframes](09-wireframes.md)

## Data & API

11. [Database Schema](10-database-schema.md) — includes explicit notes on where zero-knowledge encryption is (and isn't) relaxed, and why
12. [ER Diagram](11-er-diagram.md)
13. [API Specifications](12-api-specifications.md)

## Architecture

14. [System Architecture](13-system-architecture.md)
15. [Security Architecture](14-security-architecture.md) — read this one closely; it's the highest-stakes document in the set given the data sensitivity
16. [Technology Stack Recommendation](15-tech-stack.md)

## Delivery

17. [Development Roadmap & Sprint Planning](16-roadmap.md)
18. [Testing Strategy](17-testing-strategy.md)
19. [Deployment Plan](18-deployment-plan.md)
20. [Future Enhancements](19-future-enhancements.md)

## Key Decisions Baked Into This Docset (so they don't get silently re-litigated)

- **Global launch**, with an honestly-flagged strength concentration in SMS-alert-heavy markets (India/APAC) for Module 1 — manual entry is the universal fallback, not a second-class path.
- **On-device AI/parsing first**, cloud AI strictly opt-in and data-minimized.
- **Flutter** (not fully native, not React Native) with native plugins scoped narrowly to SMS/biometrics/OCR.
- **Full custom AWS backend** from day one, kept deliberately monolithic (not microservices) for solo-founder operability.
- **MVP = 3 core modules, security-complete, zero AI, zero add-ons.** AI and the 8 add-on modules (Asset Tracker, Password Vault, Warranty Manager, Family Mode, Emergency Kit, Goal Planner, Tax Center, Bank Account Aggregator) are explicitly Phase 2+.
- **Zero-knowledge-oriented encryption**, with exactly two documented, minimal metadata exceptions (document expiry dates, transaction direction) — see [Security Architecture §2.2](14-security-architecture.md).
- **Freemium subscription** monetization; formal security certifications (SOC 2/ISO 27001/PCI-DSS) deferred, best-practice security is not.

## Suggested Next Steps

1. Read [Security Architecture](14-security-architecture.md) and [Roadmap Sprint 0](16-roadmap.md) together — Sprint 0's risk spikes exist specifically to de-risk this document's assumptions before the full build commits to them.
2. Run the two Sprint-0-blocking verifications called out in [PRD §10](03-prd.md): current Google Play SMS-permission policy, and the target bank-SMS-format coverage list.
3. Set up the actual repository (this docs folder currently lives outside version control — initializing git and committing this docset as the first commit is a reasonable first engineering action).
