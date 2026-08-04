import 'package:flutter/foundation.dart';

/// Backend base URL for local development against the Fastify service in
/// ../backend (see backend/README.md - `npm run dev` on port 3000).
///
/// Android emulators can't reach the host machine via `localhost` - they
/// need the special alias `10.0.2.2`. Everything else running on the same
/// machine as the backend (Chrome, Windows desktop) uses `localhost`
/// directly. This is a dev-only convenience; production builds will point
/// at the real deployed API (see docs/18-deployment-plan.md) via a build
/// flavor / --dart-define, not this switch.
String get apiBaseUrl {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return 'http://10.0.2.2:3000';
  }
  return 'http://localhost:3000';
}
