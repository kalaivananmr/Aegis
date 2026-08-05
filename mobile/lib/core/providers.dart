import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'crypto/crypto_service.dart';
import 'crypto/device_key_service.dart';
import 'db/app_database.dart';
import 'network/api_client.dart';
import 'network/step_up_service.dart';
import 'storage/secure_token_storage.dart';

/// Shared, app-wide providers. Feature-specific providers (auth, finance,
/// vault, bills) live under their own feature folder and depend on these.

final tokenStorageProvider = Provider<SecureTokenStorage>((ref) {
  return SecureTokenStorage();
});

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(ref.watch(tokenStorageProvider));
});

final cryptoServiceProvider = Provider<CryptoService>((ref) {
  return CryptoService();
});

final deviceKeyServiceProvider = Provider<DeviceKeyService>((ref) {
  return DeviceKeyService();
});

/// Not autoDispose and not a singleton-forever either - a fresh
/// StepUpService per provider container lifetime is fine since its only
/// state is an in-memory token cache that's harmless to lose (worst case:
/// one extra challenge/verify round trip).
final stepUpServiceProvider = Provider<StepUpService>((ref) {
  return StepUpService(ref.watch(apiClientProvider), ref.watch(deviceKeyServiceProvider));
});

/// Local-first source of truth (Drift/SQLite) - see core/db/app_database.dart.
/// Single shared instance for the app's lifetime; disposed when the last
/// listener goes away (e.g. on full app teardown, not on logout - the DB
/// file itself persists across logins per-device, per docs/13-system-
/// architecture.md's local-first model).
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});
