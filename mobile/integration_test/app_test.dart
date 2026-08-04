// Drives the REAL app (real HTTP calls, real secure storage) against a
// locally running backend (../backend, `npm run dev` on :3000) - not a
// mocked widget test. This is the mobile-side equivalent of the scripted
// Node smoke tests used to verify the backend: proof the thing actually
// works end to end, not just that it compiles.
//
// Run with the backend up:
//   flutter test integration_test/app_test.dart -d chrome
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:aegis/app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Signup -> Dashboard -> Log out -> back to Welcome', (tester) async {
    final uniqueEmail = 'agent+${DateTime.now().millisecondsSinceEpoch}@example.com';
    const password = 'correct-horse-battery-staple';

    await tester.pumpWidget(const ProviderScope(child: AegisApp()));
    // Initial auth-session restore (secure storage read) + splash redirect.
    await tester.pumpAndSettle(const Duration(seconds: 2));

    expect(find.text('Get Started'), findsOneWidget, reason: 'Should start on the Welcome screen');

    await tester.tap(find.byKey(const Key('welcome-get-started-button')));
    await tester.pumpAndSettle();

    expect(find.text('Create your account'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('signup-email-field')), uniqueEmail);
    await tester.enterText(find.byKey(const Key('signup-password-field')), password);
    await tester.tap(find.byKey(const Key('signup-submit-button')));

    // Real network round-trip to the backend (signup -> Argon2id hash ->
    // JWT issuance) - give it real wall-clock time, not just a frame pump.
    await tester.pumpAndSettle(const Duration(seconds: 5));

    expect(
      find.text(uniqueEmail),
      findsOneWidget,
      reason: 'Dashboard should show the signed-up account email, proving the '
          'session round-tripped through the real backend and back',
    );

    // Bottom nav to Settings, then log out.
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text(uniqueEmail), findsOneWidget, reason: 'Settings should show the same session');

    await tester.tap(find.byKey(const Key('logout-button')));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    expect(
      find.text('Get Started'),
      findsOneWidget,
      reason: 'Logging out should clear the session and return to Welcome',
    );

    // --- Second run: log back in with the same credentials (proves the
    // password was actually persisted/hashed correctly server-side, not
    // just that signup's immediate response worked). ---
    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();

    // Login screen has no separate keys - only its own two TextFormFields
    // are on screen at this point, so finding by type/index is unambiguous.
    final loginFields = find.byType(TextFormField);
    await tester.enterText(loginFields.at(0), uniqueEmail);
    await tester.enterText(loginFields.at(1), password);
    await tester.tap(find.text('Log In').last);
    await tester.pumpAndSettle(const Duration(seconds: 5));

    expect(
      find.text(uniqueEmail),
      findsOneWidget,
      reason: 'Logging back in with the same credentials should reach the Dashboard again',
    );
  });
}
