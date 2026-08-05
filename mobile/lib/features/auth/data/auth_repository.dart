import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import '../../../core/crypto/crypto_service.dart';
import '../../../core/crypto/device_key_service.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/secure_token_storage.dart';

class AuthSession {
  AuthSession({required this.userId, required this.email, required this.subscriptionTier});
  final String userId;
  final String email;
  final String subscriptionTier;
}

/// Backend's signup/login schema only accepts "android"|"ios" (matches the
/// real product's target platforms - see backend/src/modules/auth/auth.schemas.ts).
/// When developing/testing on Chrome or Windows desktop (no Android/iOS
/// device available on this machine yet), there's no truthful value to send,
/// so this defaults to "android" as an explicit, commented placeholder - it
/// only affects the stored Device.platform metadata, nothing behavioral.
String _devicePlatform() {
  if (!kIsWeb && Platform.isIOS) return 'ios';
  if (!kIsWeb && Platform.isAndroid) return 'android';
  return 'android'; // dev-only placeholder for web/desktop testing
}

class AuthRepository {
  AuthRepository(
    this._apiClient,
    this._tokenStorage,
    this._cryptoService,
    this._deviceKeyService,
  );

  final ApiClient _apiClient;
  final SecureTokenStorage _tokenStorage;
  final CryptoService _cryptoService;
  final DeviceKeyService _deviceKeyService;

  Future<AuthSession> signup({required String email, required String password}) async {
    final response = await runApiCall(
      () => _apiClient.dio.post(
        '/v1/auth/signup',
        data: {'email': email, 'password': password, 'platform': _devicePlatform()},
      ),
    );
    return _persistAndReturnSession(response.data as Map<String, dynamic>, password);
  }

  Future<AuthSession> login({required String email, required String password}) async {
    final response = await runApiCall(
      () => _apiClient.dio.post(
        '/v1/auth/login',
        data: {'email': email, 'password': password, 'platform': _devicePlatform()},
      ),
    );
    return _persistAndReturnSession(response.data as Map<String, dynamic>, password);
  }

  Future<void> logout() async {
    final deviceId = await _tokenStorage.deviceId;
    if (deviceId != null) {
      try {
        await runApiCall(
          () => _apiClient.dio.post('/v1/auth/logout', data: {'deviceId': deviceId}),
        );
      } catch (_) {
        // Best-effort - the device session gets cleaned up server-side by
        // refresh-token expiry even if this call fails (offline, etc.); the
        // important part is clearing the local session below regardless.
      }
    }
    await _tokenStorage.clear();
  }

  Future<AuthSession> _persistAndReturnSession(
    Map<String, dynamic> data,
    String password,
  ) async {
    final user = data['user'] as Map<String, dynamic>;
    final encryptionSalt = user['encryptionSalt'] as String;

    // Derive once here (needs the plaintext password, only available at this
    // moment) and cache the raw key bytes in secure storage - subsequent
    // cold starts read the cached key via restoreSession() instead of
    // asking for the password again. See SecureTokenStorage's doc comment
    // for why this differs from the (still-unbuilt) full Master Key design.
    final key = await _cryptoService.deriveKey(password: password, saltBase64: encryptionSalt);
    final keyBytes = await _cryptoService.keyToBytes(key);

    await _tokenStorage.saveSession(
      accessToken: data['accessToken'] as String,
      refreshToken: data['refreshToken'] as String,
      deviceId: data['deviceId'] as String,
      userId: user['id'] as String,
      email: user['email'] as String,
      encryptionSalt: encryptionSalt,
    );
    await _tokenStorage.saveEncryptionKey(keyBytes);

    // Best-effort - Vault step-up just self-heals via StepUpService's
    // DEVICE_KEY_NOT_REGISTERED retry path if this fails (offline signup,
    // etc.), so a failure here shouldn't block auth from succeeding.
    try {
      await _deviceKeyService.registerWithBackend(_apiClient);
    } catch (_) {}

    return AuthSession(
      userId: user['id'] as String,
      email: user['email'] as String,
      subscriptionTier: user['subscriptionTier'] as String,
    );
  }

  Future<AuthSession?> restoreSession() async {
    if (!await _tokenStorage.hasSession()) return null;
    final userId = await _tokenStorage.userId;
    final email = await _tokenStorage.email;
    if (userId == null || email == null) return null;
    // Sprint-1 scope: trust the locally stored session and let the API
    // client's 401-refresh interceptor discover/handle an actually-expired
    // or revoked session on the first real request, rather than spending an
    // extra round trip validating on every cold start.
    return AuthSession(userId: userId, email: email, subscriptionTier: 'free');
  }
}
