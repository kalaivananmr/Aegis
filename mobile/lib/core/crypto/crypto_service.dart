import 'dart:convert';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';

/// Client-side encryption for anything synced to the backend. The backend
/// (backend/src/modules/sync/entities/*.ts) requires ciphertext for fields
/// like amountEncrypted/nameEncrypted/counterpartyEncrypted and never
/// decrypts them - this is what actually produces that ciphertext.
///
/// Simplified vs. the full Secure-Enclave-authorized Master Key hierarchy in
/// docs/14-security-architecture.md §2 (device-bound keys, biometric-gated
/// unlock - that's Vault-adjacent work, not yet built). This is still a
/// REAL working encryption layer, not a placeholder: AES-256-GCM with a key
/// derived from the user's password via PBKDF2-HMAC-SHA256, using a salt
/// that's generated once server-side at signup and returned on every
/// login (see AuthRepository) so every device the user logs into derives
/// the SAME key from the same password+salt - required for device B to
/// decrypt data device A encrypted and synced.
///
/// The derived key itself never leaves the device and the server never
/// receives the password or the key - only the (non-secret) salt passes
/// through the server, which does not weaken that property.
class CryptoService {
  static const _pbkdf2Iterations = 210000; // OWASP 2023 minimum for PBKDF2-HMAC-SHA256
  static final _aesGcm = AesGcm.with256bits();
  static final _pbkdf2 = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: _pbkdf2Iterations,
    bits: 256,
  );

  Future<SecretKey> deriveKey({required String password, required String saltBase64}) {
    return _pbkdf2.deriveKeyFromPassword(
      password: password,
      nonce: base64Decode(saltBase64),
    );
  }

  /// Encrypts [plaintext] and returns a base64 string combining nonce +
  /// ciphertext + MAC - exactly the base64-ciphertext shape every
  /// `*Encrypted` field in the backend's sync API expects.
  Future<String> encryptToBase64(SecretKey key, String plaintext) async {
    final secretBox = await _aesGcm.encrypt(utf8.encode(plaintext), secretKey: key);
    return base64Encode(secretBox.concatenation());
  }

  Future<String> decryptFromBase64(SecretKey key, String base64Ciphertext) async {
    final bytes = base64Decode(base64Ciphertext);
    final secretBox = SecretBox.fromConcatenation(
      bytes,
      nonceLength: _aesGcm.nonceLength,
      macLength: _aesGcm.macAlgorithm.macLength,
    );
    final decrypted = await _aesGcm.decrypt(secretBox, secretKey: key);
    return utf8.decode(decrypted);
  }

  /// Raw-bytes variants for encrypting file blobs (Vault documents) - sent
  /// as the request body directly (`application/octet-stream`), not
  /// embedded in JSON, so no base64 layer here unlike the *Encrypted JSON
  /// fields above.
  Future<Uint8List> encryptBytes(SecretKey key, List<int> plaintext) async {
    final secretBox = await _aesGcm.encrypt(plaintext, secretKey: key);
    return Uint8List.fromList(secretBox.concatenation());
  }

  Future<Uint8List> decryptBytes(SecretKey key, List<int> ciphertext) async {
    final secretBox = SecretBox.fromConcatenation(
      ciphertext,
      nonceLength: _aesGcm.nonceLength,
      macLength: _aesGcm.macAlgorithm.macLength,
    );
    final decrypted = await _aesGcm.decrypt(secretBox, secretKey: key);
    return Uint8List.fromList(decrypted);
  }

  /// Raw key bytes, for storing the derived key in secure storage so the
  /// app doesn't need to re-derive (and doesn't need to keep the password
  /// in memory) on every subsequent cold start - mirrors how session
  /// tokens are handled in SecureTokenStorage.
  Future<Uint8List> keyToBytes(SecretKey key) async {
    return Uint8List.fromList(await key.extractBytes());
  }

  SecretKey keyFromBytes(Uint8List bytes) => SecretKey(bytes);
}
