import 'package:dio/dio.dart';
import '../config/app_config.dart';
import '../storage/secure_token_storage.dart';
import 'api_exception.dart';

const _unauthenticatedPaths = [
  '/v1/auth/signup',
  '/v1/auth/login',
  '/v1/auth/refresh',
];

/// Thin Dio wrapper that attaches the access token to every authenticated
/// request and transparently refreshes it on a single 401, per the rotating
/// refresh-token scheme in backend/src/modules/auth/auth.routes.ts. A single
/// in-flight refresh is shared across concurrent 401s (`_refreshing`) so a
/// burst of parallel requests doesn't each try to rotate the refresh token
/// and race each other into invalidating one another's new token.
class ApiClient {
  ApiClient(this._tokenStorage) : dio = Dio(BaseOptions(baseUrl: apiBaseUrl)) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (!_unauthenticatedPaths.contains(options.path)) {
            final token = await _tokenStorage.accessToken;
            if (token != null) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final alreadyRetried = error.requestOptions.extra['retried'] == true;
          if (error.response?.statusCode == 401 &&
              !alreadyRetried &&
              !_unauthenticatedPaths.contains(error.requestOptions.path)) {
            try {
              await _refreshAccessToken();
              final retryOptions = error.requestOptions
                ..extra['retried'] = true;
              final token = await _tokenStorage.accessToken;
              retryOptions.headers['Authorization'] = 'Bearer $token';
              final response = await dio.fetch(retryOptions);
              handler.resolve(response);
              return;
            } catch (_) {
              await _tokenStorage.clear();
              onSessionExpired?.call();
            }
          }
          handler.next(error);
        },
      ),
    );
  }

  final Dio dio;
  final SecureTokenStorage _tokenStorage;

  /// Set by AuthProvider so it can react (redirect to login) when a refresh
  /// attempt fails and the session is cleared out from under it.
  void Function()? onSessionExpired;

  Future<void>? _refreshInFlight;

  Future<void> _refreshAccessToken() {
    return _refreshInFlight ??= _doRefresh().whenComplete(() {
      _refreshInFlight = null;
    });
  }

  Future<void> _doRefresh() async {
    final refreshToken = await _tokenStorage.refreshToken;
    final deviceId = await _tokenStorage.deviceId;
    if (refreshToken == null || deviceId == null) {
      throw ApiException(statusCode: null, code: 'NO_SESSION', message: 'No session to refresh.');
    }
    final response = await Dio(BaseOptions(baseUrl: apiBaseUrl)).post(
      '/v1/auth/refresh',
      data: {'refreshToken': refreshToken, 'deviceId': deviceId},
    );
    await _tokenStorage.updateTokens(
      accessToken: response.data['accessToken'] as String,
      refreshToken: response.data['refreshToken'] as String,
    );
  }
}

/// Unwraps DioException into the app's own ApiException type so calling
/// code never has to know about Dio specifically.
Future<T> runApiCall<T>(Future<T> Function() call) async {
  try {
    return await call();
  } on DioException catch (e) {
    throw ApiException.fromDioError(e);
  }
}
