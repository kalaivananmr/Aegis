import '../crypto/device_key_service.dart';
import 'api_client.dart';
import 'api_exception.dart';

/// Orchestrates the Vault step-up flow (docs/12-api-specifications.md §5):
/// request a single-use server challenge, sign it with the device's Ed25519
/// key, exchange the signature for a short-lived step-up token. Callers
/// (VaultRepository) attach the token as `X-Step-Up-Token` on file
/// upload/download requests - see backend/src/middleware/requireStepUp.ts.
///
/// Tokens are cached in memory for their ~5-minute lifetime so viewing
/// several documents in one session doesn't re-run the challenge/sign/
/// verify round trip every time; a fresh app launch always starts with no
/// cached token, matching "step-up per Vault session" intent even though
/// the biometric-gated UI prompt itself is still unbuilt (see
/// mobile/README.md).
class StepUpService {
  StepUpService(this._apiClient, this._deviceKeyService);

  final ApiClient _apiClient;
  final DeviceKeyService _deviceKeyService;

  String? _cachedToken;
  DateTime? _cachedExpiry;

  Future<String> getValidToken() async {
    final now = DateTime.now();
    if (_cachedToken != null && _cachedExpiry != null && now.isBefore(_cachedExpiry!)) {
      return _cachedToken!;
    }
    return _requestNewToken();
  }

  Future<String> _requestNewToken({bool retriedAfterRegister = false}) async {
    try {
      final challengeResponse = await runApiCall(
        () => _apiClient.dio.post('/v1/auth/step-up/challenge'),
      );
      final data = challengeResponse.data as Map<String, dynamic>;
      final challengeId = data['challengeId'] as String;
      final nonce = data['nonce'] as String;

      final signature = await _deviceKeyService.signChallenge(nonce);

      final verifyResponse = await runApiCall(
        () => _apiClient.dio.post(
          '/v1/auth/step-up/verify',
          data: {'challengeId': challengeId, 'signature': signature},
        ),
      );
      final verifyData = verifyResponse.data as Map<String, dynamic>;
      final token = verifyData['stepUpToken'] as String;
      final expiresIn = verifyData['expiresIn'] as int; // seconds

      _cachedToken = token;
      // Shave a safety margin off the real expiry for clock skew/latency.
      _cachedExpiry = DateTime.now().add(Duration(seconds: expiresIn - 10));
      return token;
    } on ApiException catch (e) {
      // Self-healing: if this device's key was never registered (e.g. the
      // eager registration at login failed silently - offline, etc.),
      // register now and retry once rather than leaving Vault permanently
      // broken until the next login.
      if (e.code == 'DEVICE_KEY_NOT_REGISTERED' && !retriedAfterRegister) {
        await _deviceKeyService.registerWithBackend(_apiClient);
        return _requestNewToken(retriedAfterRegister: true);
      }
      rethrow;
    }
  }

  void invalidate() {
    _cachedToken = null;
    _cachedExpiry = null;
  }
}
