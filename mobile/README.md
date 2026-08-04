# Aegis Mobile — App Shell + Auth (Sprint 1)

Flutter (Riverpod + go_router) client for the Aegis app, targeting the sync API already built in [`../backend`](../backend). This is the [Roadmap Sprint 1](../docs/16-roadmap.md) scope: auth, session handling, and the bottom-tab app shell — the foundation the three core modules (Finance, Vault, Bills) get built on top of next, following the same backend-first, module-by-module order already used for the API.

## What's here

- **Auth flow:** Welcome → Signup/Login → Dashboard, calling the real `/v1/auth/*` endpoints in `../backend`. Session (access token, refresh token, device id) is stored via `flutter_secure_storage` (Keychain/Keystore-backed) — see `lib/core/storage/secure_token_storage.dart`.
- **API client:** `lib/core/network/api_client.dart` — a Dio wrapper that attaches the access token to requests and transparently rotates it on a 401 via the backend's single-use refresh-token scheme, with a shared in-flight refresh so concurrent requests don't race each other into invalidating one another's new token.
- **App shell:** `lib/routing/app_shell.dart` + `lib/routing/app_router.dart` — persistent bottom-tab navigation (Home/Finance/Vault/Bills/Settings, per [docs/08-navigation-flow.md](../docs/08-navigation-flow.md)) via `StatefulShellRoute.indexedStack`, with an auth-aware redirect so unauthenticated users can't reach the shell and authenticated users can't linger on the auth screens.
- **Dashboard:** empty-state cards per [docs/07-ui-screens.md](../docs/07-ui-screens.md) — real content gets wired in as each module's client-side data layer is built.
- **Finance/Vault/Bills tabs:** placeholders — next up, in that order, matching the backend build order.

## What's explicitly NOT here yet

- **Local SQLite (Drift) mirror** — the app currently talks to the backend directly rather than being offline-first with local-as-source-of-truth (the architecture in [docs/13-system-architecture.md](../docs/13-system-architecture.md)). That local-first data layer arrives with Module 1's UI, since it's meaningless to build before there's PFM data to store.
- **Client-side encryption / Master Key hierarchy** — [Security Architecture §2](../docs/14-security-architecture.md)'s key hierarchy is unbuilt. Nothing sensitive is stored yet (this sprint is just auth session tokens), so there's nothing to encrypt yet, but this is a hard gate before any real Finance/Vault data touches the device.
- **Biometric unlock, PIN, session timeout, recovery key** (FR-AUTH-02 through 06) — session currently persists indefinitely once logged in; the step-up/biometric layer is Vault-adjacent work, built alongside the Vault module.
- **SMS permission/parsing, OCR, native platform channels** — no native plugin code exists yet beyond what `flutter_secure_storage` itself provides.

## How this was actually verified (not just "it compiles")

`flutter analyze` is clean and a basic widget test passes, but neither of those proves the app *works* — so it was driven end-to-end for real:

- **Real device, not just code review:** [`integration_test/app_test.dart`](integration_test/app_test.dart) runs the actual compiled app on a booted Android emulator (Pixel_6 AVD, via the Android SDK already present on this machine) against the real backend (`../backend`, `npm run dev`), doing genuine network round trips — not mocks.
- **What it proved:** sign up with a unique email → land on the Dashboard showing that exact email (proves the session round-tripped through real Argon2id hashing and JWT issuance, not a stub) → navigate to Settings via the bottom nav → log out → land back on Welcome → log back in with the *same* credentials → reach the Dashboard again (proves the password was actually persisted and verifiable server-side, not just accepted once).
- **A real bug this caught:** the first attempt failed with `Bad state: Cannot use "ref" after the widget was disposed` — after a successful signup, the router's auth-redirect unmounts `SignupScreen` before an unguarded `ref.read()` call after the `await` ran. Widget review alone likely wouldn't have caught this (it only manifests under real async timing); the fix was checking `mounted` immediately after the `await`, before touching `ref` again, in both `signup_screen.dart` and `login_screen.dart`.
- **A false alarm worth knowing about:** an earlier run appeared to fail at "should start on Welcome screen" — turned out the *previous* interrupted test run had already saved a real session to the emulator's secure storage before being killed, so the app correctly resumed straight to the Dashboard on the next cold start. That's session persistence working as intended, not a bug — just a test-isolation gap (clear app data / uninstall between runs if you hit this).

## Running locally

Requires the Flutter SDK, an Android emulator or device (or `-d chrome` for a quick web-build preview — note the [SMS-reading/biometric caveats](#whats-explicitly-not-here-yet) don't apply/work there), and the backend running.

```bash
# 1. Backend (separate terminal, from ../backend)
npm run db:up && npm run dev

# 2. This app
flutter pub get
flutter run -d <device-id>          # flutter devices to list options
```

Run the real end-to-end check (needs a booted emulator/device + the backend up):

```bash
flutter test integration_test/app_test.dart -d <device-id>
```

## Dev-only detail worth knowing

`lib/features/auth/data/auth_repository.dart` sends `platform: "android"` to the backend's signup/login even when running on Chrome/Windows desktop during development, since the backend schema only accepts `"android"|"ios"` (the real target platforms) and there's no truthful value for a dev-only web/desktop test run. It only affects stored `Device.platform` metadata — see the comment there.
