import 'package:dio/dio.dart';

/// Mirrors the backend's error envelope (backend/src/utils/errors.ts /
/// docs/12-api-specifications.md §9): `{ error: { code, message, request_id } }`.
class ApiException implements Exception {
  ApiException({required this.statusCode, required this.code, required this.message});

  final int? statusCode;
  final String code;
  final String message;

  factory ApiException.fromDioError(DioException e) {
    final data = e.response?.data;
    if (data is Map && data['error'] is Map) {
      final error = data['error'] as Map;
      return ApiException(
        statusCode: e.response?.statusCode,
        code: (error['code'] as String?) ?? 'UNKNOWN_ERROR',
        message: (error['message'] as String?) ?? 'Something went wrong.',
      );
    }
    return ApiException(
      statusCode: e.response?.statusCode,
      code: 'NETWORK_ERROR',
      message: e.message ?? 'Could not reach the server.',
    );
  }

  @override
  String toString() => 'ApiException($code): $message';
}
