# Aegis Mobile — App Shell + Auth + Finance + Vault (Modules 1 & 2)

Flutter (Riverpod + go_router) client for the Aegis app, targeting the sync API already built in [`../backend`](../backend). Covers [Roadmap Sprint 1](../docs/16-roadmap.md) (auth, session, app shell), Sprint 2's manual-entry scope for Module 1/PFM (accounts + transactions), and a working slice of Module 2/Vault (document capture, step-up auth, encrypted file storage). Bills (Module 3) is next, matching the backend's build order.

## What's here

- **Auth flow:** Welcome → Signup/Login → Dashboard, calling the real `/v1/auth/*` endpoints in `../backend`.
- **Client-side encryption:** `lib/core/crypto/crypto_service.dart` — AES-256-GCM with a key derived from the user's password via PBKDF2-HMAC-SHA256 (210k iterations). The salt is generated once server-side at signup (`backend`'s `User.encryptionSalt`) and returned on every login, so every device the same user logs into derives the *same* key from the same password. Simplified stand-in for the full Secure-Enclave Master Key hierarchy ([Security Architecture §2](../docs/14-security-architecture.md), still unbuilt), but genuinely working encryption — it's what produces the ciphertext the backend's `*Encrypted` fields require, for both JSON string fields and raw file bytes (`encryptBytes`/`decryptBytes`).
- **Local-first data layer:** `lib/core/db/app_database.dart` (Drift/SQLite) is the source of truth for the UI. `FinanceRepository` and `VaultRepository` each reconcile their tables with the backend afterward via the same per-entity-cursor sync protocol the backend implements.
- **Finance tab:** account cards + transaction list, add-account/add-transaction forms. Categories/budgets/reports/SMS parsing still out of scope (Sprint 2's "manual path first" slice).
- **Vault tab:** step-up-gated document list, add-document flow (camera/gallery capture via `image_picker`, manual field entry - no OCR yet), document detail with decrypted image view.
  - **Real Ed25519 device identity:** `lib/core/crypto/device_key_service.dart` generates a keypair once per install, registers the public key with the backend (`POST /v1/devices/me/vault-key`) right after every login.
  - **Real step-up handshake:** `lib/core/network/step_up_service.dart` requests a challenge, signs it with the device's Ed25519 key, exchanges the signature for a short-lived step-up token (cached ~5 min) - exactly the flow `backend/src/modules/vault/stepup.routes.ts` expects. A stolen access token alone cannot pass this.
  - **File encryption:** documents are encrypted client-side before `PUT /v1/documents/:id/file` and decrypted client-side after `GET` - the backend only ever stores/serves opaque bytes.
- **Dashboard:** total balance, this month's income/expense, and recent transactions from real local data; Bills card stays empty-state until that module lands.
- **API client:** `lib/core/network/api_client.dart` — Dio wrapper with transparent access-token rotation on 401.
- **App shell:** persistent bottom-tab navigation via `StatefulShellRoute.indexedStack`, auth-aware redirect.

## What's explicitly NOT here yet

- **OCR** (ML Kit text recognition) — Vault's "Add Document" flow is entirely manual entry (document type, title, optional number, optional expiry). This is the documented OCR-failure fallback path in [PRD §4.1](../docs/03-prd.md), used here as the primary path rather than a fallback. Deliberately deferred: real ML Kit integration is a meaningful native-dependency addition, and can't be verified meaningfully on an emulator anyway (no real document to scan, no way to assert OCR accuracy against a synthetic test image).
- **Categories, budgets, reports, SMS parsing, recurring-expense detection** (rest of Module 1).
- **The full Master Key hierarchy** (device-bound *content*-encryption keys, biometric-gated unlock, multi-device key handoff via QR — [Security Architecture §2.1](../docs/14-security-architecture.md)) — distinct from the Vault step-up device key, which IS built. Today's content-encryption key is password-derived and cached in secure storage, not hardware-bound.
- **Biometric/PIN prompt UI** (FR-AUTH-02/03) — the Vault "Unlock" gate performs the *real* cryptographic step-up handshake, but the button itself isn't gated behind an actual fingerprint/Face ID/PIN prompt yet. See `vault_screen.dart`'s doc comment for the precise line between what's real (the crypto) and what's a stand-in (the UI trigger for it).
- **Whole-database-at-rest encryption** (e.g. SQLCipher) — local Drift storage (both Finance and Vault) is plaintext; only data leaving the device is encrypted.
- **Bills tab** — placeholder, next up.

## How this was actually verified (not just "it compiles")

`flutter analyze` is clean; three [`integration_test/app_test.dart`](integration_test/app_test.dart) tests drive the actual compiled app on a booted Android emulator against the real backend — real network calls, real encryption, real local database, not mocks:

1. **Signup → Dashboard → Log out → Welcome → Log back in → Dashboard.** Proves the session round-trips through real Argon2id hashing and JWT issuance, and the password is verifiable server-side on a second login, not just accepted once.
2. **Add account + transaction reach the backend as real ciphertext.** Adds data through the actual UI, confirms instant local-first rendering, then independently pulls straight from `/v1/sync/pull` and decrypts with the same `CryptoService`, asserting the values match exactly and plaintext never appears on the wire.
3. **Vault: document + encrypted file survive a real upload/download round trip.** Signs up, unlocks Vault (real Ed25519 challenge/sign/verify), adds a document (via `VaultRepository` directly with a synthetic file, since `image_picker`'s native UI can't be driven by widget-level taps - see the test's comment), confirms it renders instantly, syncs, then independently: pulls metadata and decrypts it, confirms fetching the file **without** a step-up token is rejected with 401 even with a valid access token, then fetches it **with** a real step-up token and confirms the decrypted bytes exactly match what was uploaded.

**Bugs/gaps this process caught, worth knowing about:**
- Test 1 initially failed with `Bad state: Cannot use "ref" after the widget was disposed` — a real bug (unguarded `ref.read()` after an `await`, once the router unmounted the screen on successful signup). Fixed in both `signup_screen.dart` and `login_screen.dart` by checking `mounted` immediately after the `await`.
- Running tests back-to-back initially failed test 2 at "should start on Welcome screen" — test 1 ends *logged in*, and secure storage persists across `testWidgets` blocks in the same process like real device storage. Not an app bug - fixed by clearing `SecureTokenStorage` at the start of each test (`resetDeviceState()`).
- Hit real Android emulator flakiness mid-session: the package manager service crashed after extended uptime (`adb uninstall`/`pm` calls failed with "Can't find service: package" while basic shell commands still worked) — required a full emulator restart, not a code fix.
- `image_picker` triggers "Building with plugins requires symlink support" on Windows desktop builds (Developer Mode not enabled on this dev machine) - irrelevant for Android, which is what's actually tested, but means `-d windows` won't build until Developer Mode is turned on.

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
