import 'package:dio/dio.dart';
import 'package:zt_lib_chat/src/internal/logging.dart';

/// Calls the backend endpoint that provisions a Matrix account.
///
/// This is the **only** place the lib makes a backend call.
///
/// ```
/// POST {ensureUrl}
/// Authorization: Bearer {mainAppAccessToken}   ← from host DioClient interceptor
///
/// Body:  { "uuid": "...", "environment": "...", "display_name": "..." }
///
/// Response: { "access_token"|"matrix_access_token", "user_id", "device_id",
///             "home_server"? }
/// ```
class MatrixEnsureApi {
  final Dio _dio;
  final String _ensureUrl;

  /// [dio]       — the host app's DioClient.dio (auth headers already wired)
  /// [ensureUrl] — the full URL to POST to, e.g.
  ///               'https://api.staging.zenifytrip.com/api/matrix/ensure'
  const MatrixEnsureApi({
    required Dio dio,
    required String ensureUrl,
  })  : _dio = dio,
        _ensureUrl = ensureUrl;

  // ── Factory constructor from parts ────────────────────────────────────────

  /// Build from separate [baseUrl] + [apiVersion] parts.
  ///
  /// Strips trailing slashes from [baseUrl] and leading/trailing slashes
  /// from [apiVersion] before joining, so any of these work correctly:
  ///
  /// ```
  /// baseUrl='https://api.example.com/api'  apiVersion=''   → .../api/matrix/ensure
  /// baseUrl='https://api.example.com'      apiVersion='api' → .../api/matrix/ensure
  /// baseUrl='https://api.example.com/api/' apiVersion='api' → .../api/matrix/ensure
  /// ```
  factory MatrixEnsureApi.fromParts({
    required Dio dio,
    required String baseUrl,
    required String apiVersion,
  }) {
    final base = baseUrl.replaceAll(RegExp(r'/+$'), '');
    final version = apiVersion.replaceAll(RegExp(r'^/+|/+$'), '');

    // If baseUrl already ends with the apiVersion segment, don't append again
    final url = (version.isEmpty || base.endsWith('/$version'))
        ? '$base/ensure'
        : '$base/$version/ensure';

    return MatrixEnsureApi(dio: dio, ensureUrl: url);
  }

  // ── ensure ────────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> ensure({
    required String environment,
    required String uuid,
    String? displayName,
  }) async {
    chatLog('[MatrixEnsureApi] POST $_ensureUrl '
        'env=$environment uuid=$uuid displayName=$displayName');

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        _ensureUrl,
        data: {
          'uuid': uuid,
          'environment': environment,
          if (displayName != null && displayName.isNotEmpty)
            'display_name': displayName,
        },
      );

      final data = response.data;
      if (data == null) {
        throw MatrixEnsureException(
          message: 'Empty response body from /matrix/ensure',
          statusCode: response.statusCode,
        );
      }

      _validateResponse(data);

      chatLog('[MatrixEnsureApi] success '
          'userId=${data['user_id']} deviceId=${data['device_id']}');

      return data;
    } on MatrixEnsureException {
      rethrow;
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode;
      final responseData = e.response?.data;

      chatLog('[MatrixEnsureApi] DioException '
          'status=$statusCode body=$responseData');

      throw MatrixEnsureException(
        message: _extractErrorMessage(responseData) ??
            'Network error calling /matrix/ensure: ${e.message}',
        statusCode: statusCode,
        cause: e,
      );
    }
  }

  // ── helpers ───────────────────────────────────────────────────────────────

  void _validateResponse(Map<String, dynamic> data) {
    final accessToken = data['matrix_access_token'] ?? data['access_token'];
    final missing = [
      if (accessToken == null) 'access_token / matrix_access_token',
      if (data['user_id'] == null) 'user_id',
      if (data['device_id'] == null) 'device_id',
    ];
    if (missing.isNotEmpty) {
      throw MatrixEnsureException(
        message: '/matrix/ensure response missing: ${missing.join(', ')}',
      );
    }
  }

  String? _extractErrorMessage(dynamic data) {
    if (data is Map) {
      return (data['message'] ?? data['error']?['message'] ?? data['error'])
          ?.toString();
    }
    return null;
  }
}

// ── Exception ─────────────────────────────────────────────────────────────────

class MatrixEnsureException implements Exception {
  final String message;
  final int? statusCode;
  final Object? cause;

  const MatrixEnsureException({
    required this.message,
    this.statusCode,
    this.cause,
  });

  @override
  String toString() => 'MatrixEnsureException(status=$statusCode): $message'
      '${cause != null ? '\nCaused by: $cause' : ''}';
}
