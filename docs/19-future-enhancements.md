# Future Enhancements

This consolidates everything intentionally deferred elsewhere in this package, plus additional forward-looking ideas, so nothing gets lost. Nothing here is scheduled — see [Feature Prioritization](01-feature-prioritization.md) for what's actually phased/committed (Phases 2–4).

## From Feature Prioritization (already phased, restated here for completeness)

- **Phase 2 — AI layer:** AI categorization, spending suggestions, monthly summary, savings recommendations, cash flow analysis, fraud-signal detection, chatbot, document assistant.
- **Phase 3 — Add-on modules:** Asset Tracker (gold/MF/stocks/FD/EPF/PPF/NPS/real estate), Password Vault, Warranty & Service Manager, Family Mode, Emergency Kit, Goal Planner, Tax Center.
- **Phase 4 — Ecosystem:** Bank Account Aggregator (RBI AA + Plaid/TrueLayer-style), deeper investment tracking (live brokerage integration), full AI financial advisor (post regulatory review), additional locale/document-validator expansion, calendar app integration, web companion app.

## Additional Ideas Not Yet Phased (candidates for Phase 4+ or later, prioritize based on real usage data)

- **Joint/shared budgeting** (distinct from Family Mode's document sharing) — a couple/household actually co-managing one budget, not just visibility into each other's documents. Deliberately excluded from Phase 3 Family Mode scope; revisit once Family Mode's document/reminder sharing is validated.
- **Bank-grade open banking expansion beyond India/major markets** — as global usage data comes in, prioritize which non-SMS markets most need an aggregator integration rather than building broad, shallow coverage.
- **Voice-based transaction entry** ("log ₹200 for lunch" via voice) — natural extension of the manual-entry-friction-reduction goal, worth testing once core AI infra (Phase 2) exists.
- **Web/desktop companion** — likely read-only dashboard + document viewer first (lower security surface than a full write-capable web client), gauge demand before committing engineering time.
- **B2B2C distribution** (e.g., partnering with employers, banks, or insurers to offer Aegis as a value-add) — a plausible monetization expansion beyond direct-to-consumer subscriptions, but introduces a new stakeholder class (enterprise partners) and likely a different security/compliance bar (see [BRD §5](02-brd.md) stakeholder note) — treat as a distinct future initiative with its own BRD, not a bolt-on.
- **Multi-currency net worth** for users with cross-border assets — natural once Asset Tracker (Phase 3) and global expansion mature together.
- **Proactive fraud alerts beyond SMS-pattern heuristics** — e.g., cross-referencing a sudden large transaction against historical behavior patterns; genuinely useful but carries false-positive-alert-fatigue risk, needs careful UX design, not just a model upgrade.
- **Estate/inheritance planning features** — a natural long-horizon extension of "vault of everything important," relevant especially to the Family Mode persona (Meena) as her household matures; speculative, gauge demand from actual Family Mode usage first.
- **Accessibility/inclusion expansion** — voice-first mode for visually impaired users, larger low-literacy-friendly UI mode; worth prioritizing earlier than pure feature growth if user research surfaces real demand, given the app's "life admin for everyone" positioning.

## Deliberately Excluded (revisit only with strong justification, not by default)

- **Payment initiation/money movement** — stated as an out-of-scope pillar in [Product Vision §8](00-product-vision.md) and [BRD §4.2](02-brd.md); adding this would fundamentally change Aegis's regulatory classification (from a data/software tool to a payments entity) and should never be added incrementally without a dedicated legal/compliance-led initiative.
- **Data monetization/advertising** — stated trust commitment; revisiting this would contradict the core positioning against incumbents and should be treated as effectively permanently out of scope, not merely deferred.

## How to Use This Document

When a new idea comes up during or after MVP build, add it here first rather than letting it silently creep into an in-flight sprint's scope (see the [Roadmap's](16-roadmap.md) explicit warning against scope compression). Promote an item from here into [Feature Prioritization](01-feature-prioritization.md) only when it's being seriously scheduled, with its own PRD addendum.
