# User Personas

## Persona 1 — "Organized Priya" (Primary MVP persona)

- **Age/context:** 29, urban India, salaried professional (marketing manager), Android phone, tech-comfortable but not a power user.
- **Financial life:** 2 bank accounts, 1 credit card, a handful of subscriptions (streaming, gym), pays rent + a small personal loan EMI.
- **Goals:** Wants to know where her money goes without maintaining a spreadsheet; wants her Aadhaar/PAN/passport/insurance stored somewhere safer than her phone gallery, since she's had a phone stolen before; wants to stop missing the annual insurance renewal date.
- **Frustrations:** Tried a budgeting app once, abandoned it after 2 weeks because manual entry was tedious. Keeps documents as photos in her gallery, mixed in with 3,000 other photos — can never find the PAN card photo when a form asks for it.
- **How Aegis wins her:** SMS auto-detection means zero-effort tracking (her actual dealbreaker with prior apps); OCR-tagged, searchable vault solves the "where's my PAN photo" problem instantly; expiry reminders solve the insurance-lapse anxiety.
- **Primary module usage:** PFM daily (passive, checks dashboard), Vault occasionally (heavy value on the few times she needs a document), Bill Reminders weekly glance.

## Persona 2 — "Cautious Arjun" (Security-sensitive primary persona)

- **Age/context:** 38, works in IT, iPhone user, has tried multiple finance apps and uninstalled most over privacy concerns.
- **Financial life:** More complex — multiple accounts, an investment portfolio (mutual funds, stocks), a home loan EMI, dependents (spouse, one child).
- **Goals:** Wants a real net-worth picture, not just monthly spend; deeply values not having his bank credentials or SMS content sitting on someone else's server; wants a place to store family documents that isn't "just photos."
- **Frustrations:** Distrusts apps that ask for SMS/bank access without explaining what happens to the data; has been burned by a data breach notification from an unrelated app before and is now default-skeptical.
- **How Aegis wins him:** On-device-first AI/parsing story is the actual reason he'll try it (most competitors process SMS server-side); needs to see this claim substantiated (security page, no dark patterns in permission requests) before he trusts it with real documents.
- **Primary module usage:** Heavy Vault user from day one (his trust threshold is met by security posture, not by trying PFM first); PFM adoption follows once trust is established; iOS means no SMS auto-detection, so his PFM experience depends entirely on manual entry/import quality — a persona that directly stress-tests the MVP's iOS gap.

## Persona 3 — "Family Organizer Meena" (Phase 3 persona — Family Mode)

- **Age/context:** 45, manages household administration for herself, her husband, and two children (one a young adult with their own documents now).
- **Goals:** One place to track everyone's document expiries (passports, school certificates, insurance), not just her own; wants to delegate some visibility to her husband without giving him full access to her personal password vault.
- **Frustrations:** Currently the informal "family archivist" via a shared physical folder and her own memory; a missed passport renewal once caused real travel disruption.
- **How Aegis wins her:** Family Mode's shared-but-permissioned document/reminder access directly replaces her physical folder with something searchable and reminder-driven.
- **Primary module usage:** Vault + Bill Reminders in Family Mode; PFM only for her own accounts (Family Mode is explicitly not shared-finances/joint-budgeting in Phase 3 scope — see [Feature Prioritization](01-feature-prioritization.md)).

## How These Personas Drive Prioritization

- Priya validates that the **SMS-first, zero-effort PFM loop** is the MVP's core activation hook — if this doesn't land for her, the MVP's central bet is wrong.
- Arjun validates the **security/trust positioning** and is the persona to test all privacy-facing copy and consent flows against; he's also the persona most exposed to the **iOS manual-entry gap**, so his experience is the honest measure of whether that gap is acceptable at launch.
- Meena is intentionally a **Phase 3, not Phase 1** persona — her needs (Family Mode) are correctly deferred, and she should not silently creep into MVP scope discussions.
