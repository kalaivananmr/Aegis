import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Session data storage - Keychain on iOS, Keystore-backed EncryptedSharedPreferences
/// on Android, DPAPI on Windows. This holds *session* tokens only (access/refresh
/// JWTs, device id) - NOT the Master Key or any content-encryption key, which is a
/// separate, still-unbuilt piece of work (docs/14-security-architecture.md §2).
/// Losing these tokens just forces a re-login; it never risks decrypting user data.
class SecureTokenStorage {
  SecureTokenStorage() : _storage = const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _accessTokenKey = 'access_token';
  static const _refreshTokenKey = 'refresh_token';
  static const _deviceIdKey = 'device_id';
  static const _userIdKey = 'user_id';
  static const _emailKey = 'email';

  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    required String deviceId,
    required String userId,
    required String email,
  }) async {
    await Future.wait([
      _storage.write(key: _accessTokenKey, value: accessToken),
      _storage.write(key: _refreshTokenKey, value: refreshToken),
      _storage.write(key: _deviceIdKey, value: deviceId),
      _storage.write(key: _userIdKey, value: userId),
      _storage.write(key: _emailKey, value: email),
    ]);
  }

  Future<void> updateTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await Future.wait([
      _storage.write(key: _accessTokenKey, value: accessToken),
      _storage.write(key: _refreshTokenKey, value: refreshToken),
    ]);
  }

  Future<String?> get accessToken => _storage.read(key: _accessTokenKey);
  Future<String?> get refreshToken => _storage.read(key: _refreshTokenKey);
  Future<String?> get deviceId => _storage.read(key: _deviceIdKey);
  Future<String?> get userId => _storage.read(key: _userIdKey);
  Future<String?> get email => _storage.read(key: _emailKey);

  Future<bool> hasSession() async {
    final token = await accessToken;
    return token != null && token.isNotEmpty;
  }

  Future<void> clear() async {
    await _storage.deleteAll();
  }
}
