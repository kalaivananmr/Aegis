// Drives the REAL app (real HTTP calls, real secure storage) against a
// locally running backend (../backend, `npm run dev` on :3000) - not a
// mocked widget test. This is the mobile-side equivalent of the scripted
// Node smoke tests used to verify the backend: proof the thing actually
// works end to end, not just that it compiles.
//
// Run with the backend up:
//   flutter test integration_test/app_test.dart -d chrome
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:aegis/app.dart';
import 'package:aegis/core/config/app_config.dart';
import 'package:aegis/core/crypto/crypto_service.dart';
import 'package:aegis/core/storage/secure_token_storage.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Each test pumps a fresh widget tree, but secure storage (and the local
  // Drift DB) is real, on-device, persistent state shared across tests in
  // this same process - exactly like it persists across real app restarts.
  // Without this, a test run after one that ends logged-in (like the first
  // one below) would itself start already-authenticated, which is a test-
  // isolation gap, not an app bug (session persistence working correctly
  // is the whole point).
  Future<void> resetDeviceState() async {
    await SecureTokenStorage().clear();
  }

  testWidgets('Signup -> Dashboard -> Log out -> back to Welcome', (tester) async {
    await resetDeviceState();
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

  testWidgets('Add account + transaction reach the backend as real ciphertext', (tester) async {
    await resetDeviceState();
    final uniqueEmail = 'finance+${DateTime.now().millisecondsSinceEpoch}@example.com';
    const password = 'correct-horse-battery-staple';
    const accountName = 'Integration Test Checking';
    const payee = 'Integration Test Cafe';

    await tester.pumpWidget(const ProviderScope(child: AegisApp()));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    await tester.tap(find.byKey(const Key('welcome-get-started-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('signup-email-field')), uniqueEmail);
    await tester.enterText(find.byKey(const Key('signup-password-field')), password);
    await tester.tap(find.byKey(const Key('signup-submit-button')));
    await tester.pumpAndSettle(const Duration(seconds: 5));

    await tester.tap(find.text('Finance'));
    await tester.pumpAndSettle();

    // No accounts yet - the FAB should open Add Account, not Add Transaction.
    await tester.tap(find.byKey(const Key('add-transaction-fab')));
    await tester.pumpAndSettle();
    expect(find.text('Add Account'), findsWidgets);

    await tester.enterText(find.byKey(const Key('account-name-field')), accountName);
    await tester.enterText(find.byKey(const Key('account-balance-field')), '1000');
    await tester.tap(find.byKey(const Key('save-account-button')));
    await tester.pumpAndSettle(const Duration(seconds: 3));

    expect(
      find.text(accountName),
      findsOneWidget,
      reason: 'Newly added account should appear on the Finance tab instantly (local-first read)',
    );

    // With an account now present, the same FAB should open Add Transaction.
    await tester.tap(find.byKey(const Key('add-transaction-fab')));
    await tester.pumpAndSettle();
    expect(find.text('Add Transaction'), findsWidgets);

    await tester.enterText(find.byKey(const Key('transaction-amount-field')), '250');
    await tester.enterText(find.byKey(const Key('transaction-counterparty-field')), payee);
    await tester.tap(find.byKey(const Key('save-transaction-button')));
    await tester.pumpAndSettle(const Duration(seconds: 3));

    expect(find.text(payee), findsWidgets, reason: 'Newly added transaction should appear in the list');

    // --- Independent verification, bypassing the app's own UI entirely:
    // pull straight from the backend and decrypt using the same crypto
    // primitives the app uses. This proves the data genuinely reached the
    // server as ciphertext and round-trips back to the exact plaintext -
    // not just that the local UI happened to update. ---
    final tokenStorage = SecureTokenStorage();
    final crypto = CryptoService();
    final accessToken = await tokenStorage.accessToken;
    final keyBytes = await tokenStorage.encryptionKeyBytes;
    expect(accessToken, isNotNull, reason: 'Session should have persisted an access token');
    expect(keyBytes, isNotNull, reason: 'Session should have derived and cached the encryption key');
    final key = crypto.keyFromBytes(keyBytes!);

    final dio = Dio(BaseOptions(baseUrl: apiBaseUrl));
    final pullResponse = await dio.get(
      '/v1/sync/pull',
      queryParameters: {'sinceAccounts': '0', 'sinceTransactions': '0', 'limit': 500},
      options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
    );
    final changes = (pullResponse.data['changes'] as List).cast<Map<String, dynamic>>();

    final accountChange = changes.firstWhere((c) => c['entity'] == 'accounts');
    final decryptedName = await crypto.decryptFromBase64(
      key,
      (accountChange['payload'] as Map)['nameEncrypted'] as String,
    );
    expect(
      decryptedName,
      accountName,
      reason: "Backend-stored ciphertext should decrypt back to exactly what we entered",
    );

    final txnChange = changes.firstWhere((c) => c['entity'] == 'transactions');
    final decryptedPayee = await crypto.decryptFromBase64(
      key,
      (txnChange['payload'] as Map)['counterpartyEncrypted'] as String,
    );
    expect(decryptedPayee, payee);

    final rawWire = pullResponse.data.toString();
    expect(
      rawWire.contains(accountName) || rawWire.contains(payee),
      isFalse,
      reason: 'Plaintext must never appear in the raw wire response - only ciphertext should ever leave the device',
    );
  });
}
