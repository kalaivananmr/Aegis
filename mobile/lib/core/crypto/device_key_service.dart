import 'dart:convert';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../network/api_client.dart';

/// Ed25519 device identity for Vault step-up auth (docs/14-security-
/// architecture.md §3, backend/src/modules/vault/stepup.routes.ts). The
/// private key proves "this specific device is present right now" by
/// signing a fresh server-issued nonce - a stolen access token alone can't
/// produce a valid signature without it.
///
/// Simplification vs. the full design: this key lives in
/// flutter_secure_storage (Keychain/Keystore-backed, but software-level and
/// exportable), not generated inside the OS Secure Enclave/StrongBox as a
/// non-exportable hardware key gated by biometrics. That hardware-backed,
/// biometric-gated version is Vault-adjacent work tracked alongside the
/// rest of FR-AUTH-02/03 (see mobile/README.md) - this is still a REAL
/// Ed25519 keypair genuinely used for real signatures, not a stub.
///
/// The keypair is generated once per physical device install and reused
/// across logins - the backend creates a fresh Device row per login
/// (backend/src/modules/auth/auth.routes.ts issueSession), so the public
/// key is re-registered against whichever deviceId the current session has,
/// but the underlying key identity persists.
class DeviceKeyService {
  DeviceKeyService() : _storage = const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  static final _ed25519 = Ed25519();

  static const _privateKeySeedKey = 'vault_device_key_seed';

  // RFC 8410 SubjectPublicKeyInfo prefix for Ed25519 (fixed 12 bytes),
  // followed by the 32 raw public key bytes - the exact wire format the
  // backend's `crypto.createPublicKey({format: 'der', type: 'spki'})`
  // expects (see stepup.routes.ts).
  static final Uint8List _spkiPrefix = Uint8List.fromList(
    [0x30, 0x2a, 0x30, 0x05, 0x06, 0x03, 0x2b, 0x65, 0x70, 0x03, 0x21, 0x00],
  );

  Future<SimpleKeyPair> _getOrCreateKeyPair() async {
    final existingSeed = await _storage.read(key: _privateKeySeedKey);
    if (existingSeed != null) {
      return _ed25519.newKeyPairFromSeed(base64Decode(existingSeed));
    }
    final keyPair = await _ed25519.newKeyPair();
    final seed = await keyPair.extractPrivateKeyBytes();
    await _storage.write(key: _privateKeySeedKey, value: base64Encode(seed));
    return keyPair;
  }

  Future<Uint8List> _publicKeySpkiDer() async {
    final keyPair = await _getOrCreateKeyPair();
    final publicKey = await keyPair.extractPublicKey();
    return Uint8List.fromList([..._spkiPrefix, ...publicKey.bytes]);
  }

  /// Registers this device's public key with the backend for the
  /// currently-authenticated session's deviceId. Call right after
  /// signup/login, when a fresh deviceId exists. Safe to call repeatedly -
  /// the endpoint just overwrites the stored key (backend/src/modules/
  /// vault/stepup.routes.ts POST /v1/devices/me/vault-key).
  Future<void> registerWithBackend(ApiClient apiClient) async {
    final spkiDer = await _publicKeySpkiDer();
    await runApiCall(
      () => apiClient.dio.post(
        '/v1/devices/me/vault-key',
        data: {'publicKey': base64Encode(spkiDer), 'algorithm': 'ed25519'},
      ),
    );
  }

  /// Signs a step-up challenge nonce (base64) with this device's private
  /// key. Returns the signature, base64-encoded, ready for POST
  /// /v1/auth/step-up/verify.
  Future<String> signChallenge(String nonceBase64) async {
    final keyPair = await _getOrCreateKeyPair();
    final signature = await _ed25519.sign(
      base64Decode(nonceBase64),
      keyPair: keyPair,
    );
    return base64Encode(signature.bytes);
  }
}
