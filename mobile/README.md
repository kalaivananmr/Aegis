# Aegis Mobile — App Shell + Auth + Finance (Module 1)

Flutter (Riverpod + go_router) client for the Aegis app, targeting the sync API already built in [`../backend`](../backend). Covers [Roadmap Sprint 1](../docs/16-roadmap.md) (auth, session, app shell) and Sprint 2's manual-entry scope for Module 1/PFM (accounts + transactions) — Vault and Bills are next, in that order, matching the backend's build order.

## What's here

- **Auth flow:** Welcome → Signup/Login → Dashboard, calling the real `/v1/auth/*` endpoints in `../backend`.
- **Client-side encryption:** `lib/core/crypto/crypto_service.dart` — AES-256-GCM with a key derived from the user's password via PBKDF2-HMAC-SHA256 (210k iterations). The salt is generated once server-side at signup (`backend`'s `User.encryptionSalt`) and returned on every login, so every device the same user logs into derives the *same* key from the same password — required for device B to decrypt data device A encrypted and synced. This is a simplified stand-in for the full Secure-Enclave-authorized Master Key hierarchy in [Security Architecture §2](../docs/14-security-architecture.md) (still unbuilt — no device-bound key, no biometric gate on the key itself), but it's a genuinely working encryption layer, not a placeholder: it's what actually produces the ciphertext the backend's `*Encrypted` fields require.
- **Local-first data layer:** `lib/core/db/app_database.dart` (Drift/SQLite) is the source of truth for the UI, per [System Architecture](../docs/13-system-architecture.md) — every read comes from here, every write lands here instantly. `lib/features/finance/data/finance_repository.dart` reconciles it with the backend afterward (`sync()`: push local changes, encrypting on the way out → pull remote changes, decrypting on the way in), using the same per-entity-cursor protocol the backend already implements.
- **Finance tab:** account cards + transaction list, add-account and add-transaction forms, wired to the repository above. Categories/budgets/reports are intentionally out of scope for this pass (see below).
- **Dashboard:** total balance, this month's income/expense, and recent transactions are now computed from real local data; Bills/Vault cards stay empty-state until those modules land.
- **API client:** `lib/core/network/api_client.dart` — Dio wrapper with transparent access-token rotation on 401 via the backend's single-use refresh-token scheme.
- **App shell:** persistent bottom-tab navigation (`lib/routing/`) via `StatefulShellRoute.indexedStack`, auth-aware redirect.

## What's explicitly NOT here yet

- **Categories, budgets, reports, SMS parsing, recurring-expense detection** — the rest of Module 1's [PRD](../docs/03-prd.md) scope. This pass deliberately matches Sprint 2's "manual path first" slice (accounts + manual transaction entry) rather than all of Module 1 at once.
- **The full Master Key hierarchy** (device-bound keys, biometric-gated unlock, multi-device key handoff via QR — [Security Architecture §2.1](../docs/14-security-architecture.md)) — today's key derivation is real AES-256-GCM but simpler: password-derived, cached in secure storage, no biometric gate on using it once the app is unlocked.
- **Whole-database-at-rest encryption** (e.g. SQLCipher) — the local Drift DB is plaintext; only data that leaves the device (synced to the backend) is encrypted. The device itself is the trust boundary for local storage right now (app-level lock is still Vault-adjacent, unbuilt work); SQLCipher would be a reasonable defense-in-depth addition later, not solved by this pass.
- **Biometric unlock, PIN, session timeout, recovery key** (FR-AUTH-02 through 06) — Vault-adjacent work, not yet built.
- **Vault and Bills tabs** — placeholders, next up in that order.

## How this was actually verified (not just "it compiles")

`flutter analyze` is clean; two [`integration_test/app_test.dart`](integration_test/app_test.dart) tests drive the actual compiled app on a booted Android emulator against the real backend — real network calls, real encryption, real local database, not mocks:

1. **Signup → Dashboard → Log out → Welcome → Log back in → Dashboard.** Proves the session round-trips through real Argon2id hashing and JWT issuance, and that the password is actually verifiable server-side on a second login, not just accepted once.
2. **Add account + transaction reach the backend as real ciphertext.** Adds an account and a transaction through the actual UI, confirms they render instantly (local-first read), then — independently of the app's own UI — pulls straight from `/v1/sync/pull` using the same access token and decrypts the returned ciphertext using the same `CryptoService` the app uses. Asserts the decrypted values exactly match what was typed in, **and** that the raw wire response never contains the plaintext account name or payee. This is the strongest verification in the app so far: it proves the full encrypt → push → Postgres → pull → decrypt round trip actually works, not just that a screen updated.

**Bugs/gaps this process caught, worth knowing about:**
- An earlier attempt at test 1 failed with `Bad state: Cannot use "ref" after the widget was disposed` — a real bug (unguarded `ref.read()` after an `await`, once the router unmounted the screen on successful signup). Fixed in both `signup_screen.dart` and `login_screen.dart` by checking `mounted` immediately after the `await`.
- Running both integration tests in the same file back-to-back initially failed test 2 at "should start on Welcome screen" — test 1 ends *logged in*, and secure storage (like real device storage) persists across `testWidgets` blocks in the same process, so test 2 started already-authenticated. Not an app bug (that's session persistence working correctly) — fixed by clearing `SecureTokenStorage` at the start of each test (`resetDeviceState()`), not by changing app behavior.
- Hit real Android emulator flakiness mid-session: the package manager service crashed after extended uptime (`adb uninstall`/`pm` calls failed with "Can't find service: package" while basic shell commands still worked) — required a full emulator restart, not an app or test fix.

## Running locally

Requires the Flutter SDK, an Android emulator or device, and the backend running.

```bash
# 1. Backend (separate terminal, from ../backend)
npm run db:up && npm run dev

# 2. This app
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # generates lib/core/db/app_database.g.dart
flutter run -d <device-id>          # flutter devices to list options
```

Run the real end-to-end checks (needs a booted emulator/device + the backend up):

```bash
flutter test integration_test/app_test.dart -d <device-id>
```

## Dev-only detail worth knowing

`lib/features/auth/data/auth_repository.dart` sends `platform: "android"` to the backend's signup/login even when running on Chrome/Windows desktop during development, since the backend schema only accepts `"android"|"ios"` (the real target platforms) and there's no truthful value for a dev-only web/desktop test run. It only affects stored `Device.platform` metadata — see the comment there.
