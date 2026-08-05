import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Session + content-encryption-key storage - Keychain on iOS, Keystore-backed
/// EncryptedSharedPreferences on Android, DPAPI on Windows.
///
/// Holds two different kinds of secrets, worth being precise about:
///  - Session tokens (access/refresh JWTs, device id): losing these just
///    forces a re-login, never risks decrypting user data.
///  - The derived AES content-encryption key (see core/crypto/CryptoService):
///    this is what actually protects synced PFM/Vault data. It's a
///    simplified stand-in for the full Secure-Enclave-authorized Master Key
///    hierarchy in docs/14-security-architecture.md §2 (still unbuilt), but
///    it's genuinely the key used to encrypt/decrypt real data - losing it
///    without the password to re-derive it means that data is unreadable,
///    same honest trade-off the real Master Key design accepts.
class SecureTokenStorage {
  SecureTokenStorage() : _storage = const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _accessTokenKey = 'access_token';
  static const _refreshTokenKey = 'refresh_token';
  static const _deviceIdKey = 'device_id';
  static const _userIdKey = 'user_id';
  static const _emailKey = 'email';
  static const _encryptionSaltKey = 'encryption_salt';
  static const _encryptionKeyKey = 'encryption_key';

  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    required String deviceId,
    required String userId,
    required String email,
    required String encryptionSalt,
  }) async {
    await Future.wait([
      _storage.write(key: _accessTokenKey, value: accessToken),
      _storage.write(key: _refreshTokenKey, value: refreshToken),
      _storage.write(key: _deviceIdKey, value: deviceId),
      _storage.write(key: _userIdKey, value: userId),
      _storage.write(key: _emailKey, value: email),
      _storage.write(key: _encryptionSaltKey, value: encryptionSalt),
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

  Future<void> saveEncryptionKey(Uint8List keyBytes) {
    return _storage.write(key: _encryptionKeyKey, value: base64Encode(keyBytes));
  }

  Future<Uint8List?> get encryptionKeyBytes async {
    final encoded = await _storage.read(key: _encryptionKeyKey);
    return encoded == null ? null : base64Decode(encoded);
  }

  Future<String?> get accessToken => _storage.read(key: _accessTokenKey);
  Future<String?> get refreshToken => _storage.read(key: _refreshTokenKey);
  Future<String?> get deviceId => _storage.read(key: _deviceIdKey);
  Future<String?> get userId => _storage.read(key: _userIdKey);
  Future<String?> get email => _storage.read(key: _emailKey);
  Future<String?> get encryptionSalt => _storage.read(key: _encryptionSaltKey);

  Future<bool> hasSession() async {
    final token = await accessToken;
    return token != null && token.isNotEmpty;
  }

  Future<void> clear() async {
    await _storage.deleteAll();
  }
}
