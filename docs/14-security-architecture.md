# Security Architecture

This is the highest-stakes document in this package — Aegis stores government ID numbers, financial data, and (Phase 3) passwords. Treat every section here as a hard gate on the [Roadmap](16-roadmap.md), not aspirational guidance.

## 1. Threat Model (Summary)

| Threat actor | Primary concern | Key mitigation |
|---|---|---|
| Opportunistic thief with a physical, unlocked/stolen device | Casual browsing of app data | App-level PIN/biometric lock, Vault step-up re-auth, session timeout |
| Malware/other apps on the same device | Reading app storage, clipboard, screenshots of sensitive screens | OS sandboxing (baseline), encrypted local storage (defense-in-depth beyond sandboxing), `FLAG_SECURE`/screenshot-blocking on Vault and sensitive Finance screens, clipboard auto-clear after copy |
| Network attacker (MITM, rogue Wi-Fi) | Intercepting sync traffic | TLS 1.2+ everywhere, certificate pinning for API calls |
| Compromised/malicious Aegis backend or insider (worst case) | Reading user financial/document data at rest on the server | Client-side encryption (server never holds plaintext for the fields specified in [Database Schema](10-database-schema.md)) |
| Credential-stuffing / brute-force attacker | Account takeover via leaked-password reuse | Breach-list password check at signup, rate-limited login, MFA available, anomaly-based "new device" alerts |
| Aegis itself (data misuse / mission creep) | User trust erosion, regulatory exposure | Stated no-data-sale commitment, purpose limitation enforced architecturally (not just policy), documented in [Product Vision §8](00-product-vision.md) |

**Explicitly out of scope for Phase 1 threat modeling:** nation-state-level device compromise, supply-chain attacks on the OS/hardware itself — standard for a consumer app; revisit if the user base or data sensitivity profile changes materially.

## 2. Encryption & Key Management Model

### 2.1 Key Hierarchy

```
User Password/Biometric-unlocked Secret
        │
        ▼
  Master Key (derived via Argon2id from password, or
              stored in OS Secure Enclave/Keystore, unlocked by biometric)
        │
        ▼
  Key-Encryption-Key (KEK) — wraps per-entity Data Encryption Keys
        │
        ▼
  Data Encryption Keys (DEKs) — one per document/sensitive record class,
                                  used with AES-256-GCM to encrypt actual payloads
```

- **Master Key** is never transmitted to or stored by the backend in a directly usable form.
- Biometric unlock does **not** itself decrypt data — it authorizes release of the Master Key from the OS-provided secure hardware store (Android Keystore / iOS Secure Enclave), which is the standard, correct pattern (per §1's mitigation for the malware/backend-compromise threats).
- Payload encryption: AES-256-GCM (authenticated encryption — protects integrity, not just confidentiality).
- Multi-device support: each new device generates its own keypair; gaining access to the Master Key on a new device happens via a device-to-device secure handoff (QR-code-based key transfer while both devices are authenticated) or the recovery flow below — **never** by the server holding a copy of the Master Key.

### 2.2 What "Zero-Knowledge" Actually Means Here (and Where It's Relaxed)

Per your [decision](00-product-vision.md) ("on-device AI where possible, cloud AI opt-in"), Aegis targets **zero-knowledge for content**, with two explicit, documented exceptions where a small amount of metadata is server-visible for product functionality — both already flagged in [Database Schema §Design tensions](10-database-schema.md):

1. `documents.expiry_date` (plaintext) — enables server-side reminder scheduling without decryption.
2. `transactions.direction`/possibly `amount_minor` — **recommendation is to NOT relax this one**; keep transaction amounts encrypted even at the cost of computing aggregates client-side and syncing pre-computed encrypted report snapshots if performance requires it.

Every such exception must be: (a) the minimum data necessary, (b) documented here and in the privacy policy in plain language, (c) revisited at each phase's security review rather than silently expanded.

### 2.3 Searchable Encryption (Vault document search, FR-VAULT-05)

Full-text search over encrypted content without server-side decryption uses a **blind index** approach: client-side computes an HMAC (keyed by a search-specific derived key) over normalized search terms/tags at write time, stores these tokens (`documents.search_tokens`) alongside the ciphertext. Search queries compute the same HMAC client-side and match against stored tokens server-side. This leaks term-frequency/co-occurrence patterns in principle (a known, accepted limitation of blind indexing) but not content — acceptable trade-off for document tags/type, not used for free-text note search inside documents.

## 3. Authentication & Session Model

- Primary: email + Argon2id-hashed password (server-side, standard — this is separate from the client-side Master Key derivation in §2, which may also use the password as one input but never sends the password itself for decryption purposes beyond login).
- Biometric (Face ID/fingerprint) and PIN are **local, device-bound convenience unlocks** for the already-provisioned Master Key — not alternate server credentials.
- Session tokens: short-lived access JWT (e.g., 15 min) + refresh token (longer-lived, revocable per-device via `/auth/devices/{id}/revoke`).
- Step-up authentication token (`/auth/step-up`, [API Spec §5](12-api-specifications.md)) required specifically for Vault document retrieval/export — enforced server-side so a stolen access token alone cannot exfiltrate documents.
- Inactivity timeout (FR-AUTH-04) locks the app back to the biometric/PIN prompt; does not delete local decrypted session state instantly (avoid, e.g., losing an in-progress form) but does re-gate the UI.

## 4. Account Recovery — The Hard Problem

True zero-knowledge and password-reset-without-data-loss are in direct tension (if Aegis can't decrypt your data, and you lose your password/device, neither can you — by design). This must be handled honestly, not glossed over:

- At signup, the user is shown a **one-time recovery key** (a 24-word mnemonic, same UX pattern as crypto-wallet recovery) generated from the Master Key, with clear, repeated messaging: "If you lose both your password and this key, Aegis cannot recover your documents or financial data — we cannot see it either." This must not be a single easy-to-skip screen; require an explicit confirmation step (e.g., re-enter 2 random words from the phrase) before proceeding, matching industry-standard practice for this exact trade-off.
- Losing the device *with* the password/biometric intact is recoverable via re-login (Master Key re-derived from password, or restored via the recovery key).
- Losing both password and recovery key means data is **unrecoverable by design** — this is the honest cost of the zero-knowledge commitment and must be stated plainly in onboarding copy, not buried in a ToS.
- Consider (Phase 2 decision, not Phase 1-blocking): an optional, explicitly opt-in "social/cloud recovery" mode for users who prioritize convenience over maximum zero-knowledge guarantee — must be clearly a different, weaker trust tier if offered, never silently blended with the default.

## 5. Application-Level Security Controls

- Certificate pinning on all API traffic.
- `FLAG_SECURE` (Android) / screen-recording-block (iOS) on Vault screens and sensitive Finance screens — prevents screenshots/screen-recording malware and casual over-the-shoulder capture via recent-apps preview.
- Root/jailbreak detection — degrade gracefully (warn + optionally restrict Vault access) rather than hard-block, since false positives on legitimate power-user devices are common and a hard block is a poor trust signal.
- Input validation and output encoding on all user-supplied text (notes, tags) to prevent injection in any web-based support/admin tooling that later renders this data.
- Dependency scanning (Dart/Flutter packages, native plugin dependencies) in CI — a supply-chain compromise of a popular Flutter package is a realistic risk vector worth automated scanning from day one.
- Secrets (API keys, KMS references) never committed to source; managed via AWS Secrets Manager + environment-scoped config.

## 6. Compliance Posture (Phase 1: best-practice, certs deferred per [BRD](02-brd.md))

- **DPDP Act 2023 (India):** purpose limitation (data collected only for stated features), data minimization (the entire encryption architecture above is, structurally, a data-minimization control), consent for SMS/document processing captured explicitly and revocably, data principal rights (access/correction/erasure) implemented via `/data/export` and `/account/delete`.
- **GDPR (EU users, given global launch):** same rights as above map directly (Art. 15 access, Art. 17 erasure, Art. 20 portability via export); need a documented lawful basis (consent) for processing, and a data processing record (Art. 30) — lightweight but must exist even pre-certification.
- **Formal certifications (SOC 2, ISO 27001, PCI-DSS)** deferred until funded/post-traction per your decision — **however**, avoid storing full, unmasked card PANs/CVVs at all (mask/tokenize, or store only card metadata + let the OCR-scanned image itself be the encrypted "record") to structurally reduce PCI-DSS scope regardless of certification timing — this is good practice independent of when/if you certify.

## 7. Secure Development Practices (given solo, AI-assisted development)

- Every AI-generated code change touching auth, encryption, or data-access-control logic gets a **manual review pass by you specifically for security implications** before merge — this is the one category where "AI wrote it and tests pass" is not a sufficient bar, precisely because subtle logic errors in this domain (e.g., an off-by-one in an access check) are high-impact and easy to miss in a diff review.
- A security-focused review gate is built into the [Roadmap](16-roadmap.md) before any Sprint that handles real (even beta) user data — not deferred to "before launch."
- Consider an external security review/pentest (paid, one-time, scoped) before public launch even without pursuing formal certification — proportionate given the data sensitivity; budget for this explicitly rather than treating it as optional polish.

## 8. Incident Response (must exist before real user data is stored, not after)

- A documented (even if simple, 1-page) incident response plan: detection → containment → user notification timeline (legally mandated windows apply under both DPDP and GDPR, typically 72 hours for GDPR-covered breaches) → post-mortem.
- Logging/alerting (CloudWatch alarms) on anomalous access patterns (mass document downloads, repeated failed step-up auth) from day one — cheap to build now, expensive to retrofit after an incident.

## 9. Family Mode Security Note (Phase 3, flagged now for forward design awareness)

Sharing access to a household member's documents/reminders under this key-hierarchy model requires either (a) re-wrapping specific DEKs with the shared member's public key (proper, more engineering work) or (b) a separate household-level key with its own recovery/revocation semantics. Do not bolt this on casually when Phase 3 arrives — it's a genuine cryptographic design task, not just a permissions-table addition; flagged here so it isn't underestimated later.
