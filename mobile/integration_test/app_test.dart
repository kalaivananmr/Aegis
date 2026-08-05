// Drives the REAL app (real HTTP calls, real secure storage) against a
// locally running backend (../backend, `npm run dev` on :3000) - not a
// mocked widget test. This is the mobile-side equivalent of the scripted
// Node smoke tests used to verify the backend: proof the thing actually
// works end to end, not just that it compiles.
//
// Run with the backend up:
//   flutter test integration_test/app_test.dart -d chrome
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:aegis/app.dart';
import 'package:aegis/core/config/app_config.dart';
import 'package:aegis/core/crypto/crypto_service.dart';
import 'package:aegis/core/providers.dart';
import 'package:aegis/core/storage/secure_token_storage.dart';
import 'package:aegis/features/bills/presentation/providers/bills_provider.dart';
import 'package:aegis/features/finance/presentation/providers/finance_provider.dart';
import 'package:aegis/features/vault/presentation/providers/vault_provider.dart';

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

  testWidgets('Vault: document + encrypted file survive a real upload/download round trip', (
    tester,
  ) async {
    await resetDeviceState();
    final uniqueEmail = 'vault+${DateTime.now().millisecondsSinceEpoch}@example.com';
    const password = 'correct-horse-battery-staple';
    const title = 'Integration Test Passport';

    // UncontrolledProviderScope (not the plain ProviderScope the app ships
    // with) so this test can read providers directly - needed below to
    // drive VaultRepository/StepUpService without going through
    // image_picker's native UI, which integration_test cannot tap through
    // (it's outside the Flutter widget tree entirely).
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AegisApp()));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    await tester.tap(find.byKey(const Key('welcome-get-started-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('signup-email-field')), uniqueEmail);
    await tester.enterText(find.byKey(const Key('signup-password-field')), password);
    await tester.tap(find.byKey(const Key('signup-submit-button')));
    await tester.pumpAndSettle(const Duration(seconds: 5));

    await tester.tap(find.text('Vault'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('unlock-vault-button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('unlock-vault-button')));
    // Real Ed25519 challenge/sign/verify round trip against the backend.
    await tester.pumpAndSettle(const Duration(seconds: 5));

    expect(
      find.text('No documents yet. Add one with the + button below.'),
      findsOneWidget,
      reason: 'Unlocking should reveal the (empty) document list, not an error',
    );

    // A synthetic "photo" standing in for whatever image_picker would have
    // returned - what matters here is exercising the real encrypt/upload/
    // download/decrypt path, not testing image_picker itself (third-party,
    // already tested code).
    final tmpDir = await getTemporaryDirectory();
    final fakeImageFile = File(p.join(tmpDir.path, 'integration_test_doc.jpg'));
    final fakeImageBytes = Uint8List.fromList(List.generate(4096, (i) => i % 256));
    await fakeImageFile.writeAsBytes(fakeImageBytes);

    final documentId = await container.read(vaultRepositoryProvider).addDocument(
          documentType: 'passport',
          title: title,
          extractedFields: {'number': 'X1234567'},
          expiryDate: DateTime.now().add(const Duration(days: 3000)),
          imageFile: fakeImageFile,
        );

    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(
      find.text(title),
      findsOneWidget,
      reason: 'Newly added document should appear instantly (local-first read)',
    );

    await container.read(vaultRepositoryProvider).sync();
    await tester.pumpAndSettle();

    // --- Independent verification, bypassing VaultRepository's own
    // upload/download methods: pull metadata straight from the backend and
    // fetch the file via raw HTTP calls, proving the whole pipeline
    // (encrypt -> push metadata -> upload ciphertext -> Postgres/disk ->
    // pull -> download -> decrypt) genuinely works end to end. ---
    final tokenStorage = SecureTokenStorage();
    final crypto = CryptoService();
    final accessToken = await tokenStorage.accessToken;
    final keyBytes = await tokenStorage.encryptionKeyBytes;
    expect(accessToken, isNotNull);
    expect(keyBytes, isNotNull);
    final key = crypto.keyFromBytes(keyBytes!);

    final dio = Dio(BaseOptions(baseUrl: apiBaseUrl));
    final pullResponse = await dio.get(
      '/v1/sync/pull',
      queryParameters: {'sinceDocuments': '0', 'limit': 500},
      options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
    );
    final docChanges = (pullResponse.data['changes'] as List)
        .cast<Map<String, dynamic>>()
        .where((c) => c['entity'] == 'documents');
    final docChange = docChanges.firstWhere((c) => c['id'] == documentId);
    final payload = docChange['payload'] as Map<String, dynamic>;

    final decryptedFields = await crypto.decryptFromBase64(
      key,
      payload['extractedFieldsEncrypted'] as String,
    );
    expect((jsonDecode(decryptedFields) as Map)['title'], title);
    expect(payload['hasFile'], isTrue, reason: 'Backend should record the file as uploaded');

    // Fetching the file WITHOUT a step-up token must be rejected, even
    // with an otherwise-valid access token - this is the property the
    // whole step-up design exists for.
    final noStepUpAttempt = await dio.get(
      '/v1/documents/$documentId/file',
      options: Options(
        headers: {'Authorization': 'Bearer $accessToken'},
        validateStatus: (_) => true,
      ),
    );
    expect(
      noStepUpAttempt.statusCode,
      401,
      reason: 'Fetching a Vault file without a step-up token must be rejected',
    );

    // With a real step-up token (via the app's own StepUpService, exactly
    // as the UI would obtain one), the file should download and decrypt
    // back to exactly the bytes that were uploaded.
    final stepUpToken = await container.read(stepUpServiceProvider).getValidToken();
    final fileResponse = await dio.get<List<int>>(
      '/v1/documents/$documentId/file',
      options: Options(
        responseType: ResponseType.bytes,
        headers: {'Authorization': 'Bearer $accessToken', 'X-Step-Up-Token': stepUpToken},
      ),
    );
    final decryptedFileBytes = await crypto.decryptBytes(key, fileResponse.data!);
    expect(
      decryptedFileBytes,
      fakeImageBytes,
      reason: 'Downloaded + decrypted file bytes should exactly match what was uploaded',
    );
  });

  testWidgets('Bills: auto-match marks a reminder paid from a matching transaction', (
    tester,
  ) async {
    await resetDeviceState();
    final uniqueEmail = 'bills+${DateTime.now().millisecondsSinceEpoch}@example.com';
    const password = 'correct-horse-battery-staple';
    const payee = 'BSES Electricity';
    const reminderTitle = 'BSES Electricity Bill';

    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AegisApp()));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    await tester.tap(find.byKey(const Key('welcome-get-started-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('signup-email-field')), uniqueEmail);
    await tester.enterText(find.byKey(const Key('signup-password-field')), password);
    await tester.tap(find.byKey(const Key('signup-submit-button')));
    await tester.pumpAndSettle(const Duration(seconds: 5));

    await tester.tap(find.text('Bills'));
    await tester.pumpAndSettle();

    // Set up an account + a matching transaction directly via the
    // repository - the Finance UI form is already covered by the earlier
    // Finance test, so this test can focus on what's actually new: the
    // on-device auto-match heuristic (BillsRepository.runAutoMatch).
    final accountId = await container.read(financeRepositoryProvider).addAccount(
          name: 'Test Checking',
          type: 'bank',
          currency: 'INR',
          startingBalanceMinor: 500000,
        );
    final transactionId = await container.read(financeRepositoryProvider).addTransaction(
          accountId: accountId,
          direction: 'debit',
          amountMinor: 120000, // Rs 1,200.00 - matches the reminder's estimate exactly
          counterparty: payee,
          occurredAt: DateTime.now(),
        );

    // Push the transaction to the backend BEFORE the reminder references
    // it. This isn't just tidiness - it's required: the backend's
    // reminders.ts adapter validates that lastMatchedTransactionId points
    // at a transaction that actually exists server-side and belongs to
    // this user (a real ownership check, same pattern as accountId
    // validation on transactions). Skipping this step was the actual bug
    // behind this test's first two failures - it looked like a sync race
    // (and a real one was found and fixed with the _syncInFlight guard
    // along the way, worth keeping regardless), but the real cause was
    // simpler: the reminder's auto-matched push was being silently
    // rejected server-side because the transaction it pointed to didn't
    // exist there yet.
    await container.read(financeRepositoryProvider).sync();

    // Added directly for the same reason documents were in the Vault test -
    // the due-date picker is a native-ish Material widget best exercised
    // in a dedicated form test, not this logic-focused one. nextDueDate is
    // "now" so it falls inside runAutoMatch's +/-5-day window.
    final reminderId = await container.read(billsRepositoryProvider).addReminder(
          type: 'electricity',
          title: reminderTitle,
          amountEstimateMinor: 120000,
          freq: 'monthly',
          nextDueDate: DateTime.now(),
        );

    await container.read(billsRepositoryProvider).sync();
    await tester.pumpAndSettle();

    expect(
      find.text('Paid'),
      findsOneWidget,
      reason: 'A matched reminder should appear under the Paid section, not Upcoming/Due Today',
    );
    expect(find.text(reminderTitle), findsOneWidget);
    expect(
      find.textContaining('auto-matched'),
      findsOneWidget,
      reason: 'The list should indicate this reminder was auto-matched, not manually marked paid',
    );

    // --- Independent verification: pull the reminder straight from the
    // backend and confirm the match was pushed there too, with the correct
    // transaction id - not just that the local UI updated. ---
    final tokenStorage = SecureTokenStorage();
    final crypto = CryptoService();
    final accessToken = await tokenStorage.accessToken;
    final keyBytes = await tokenStorage.encryptionKeyBytes;
    final key = crypto.keyFromBytes(keyBytes!);

    final dio = Dio(BaseOptions(baseUrl: apiBaseUrl));
    final pullResponse = await dio.get(
      '/v1/sync/pull',
      queryParameters: {'sinceReminders': '0', 'limit': 500},
      options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
    );
    final reminderChanges = (pullResponse.data['changes'] as List)
        .cast<Map<String, dynamic>>()
        .where((c) => c['entity'] == 'reminders');
    final reminderChange = reminderChanges.firstWhere((c) => c['id'] == reminderId);
    final payload = reminderChange['payload'] as Map<String, dynamic>;

    final decryptedTitle = await crypto.decryptFromBase64(key, payload['titleEncrypted'] as String);
    expect(decryptedTitle, reminderTitle);
    expect(payload['status'], 'paid', reason: 'Backend should reflect the auto-match result');
    expect(
      payload['lastMatchedTransactionId'],
      transactionId,
      reason: 'Backend should record exactly which transaction this reminder was matched to',
    );
  });
}
