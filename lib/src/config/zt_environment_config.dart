/// Matrix-specific environment targets.
enum ZtEnvironment { development, staging, production }

/// All environment configuration the lib needs from the host app.
///
/// Use the named constructors instead of setting URLs manually:
/// ```dart
/// ZtEnvironmentConfig.staging(baseUrl: backend.apiBaseUrl)
/// ZtEnvironmentConfig.production(baseUrl: backend.apiBaseUrl)
/// ```
class ZtEnvironmentConfig {
  final ZtEnvironment environment;

  /// Backend API base URL — e.g. 'https://api.staging.zenifytrip.com/api'
  final String baseUrl;

  /// API version segment — leave empty if [baseUrl] already includes it.
  final String apiVersion;

  /// Matrix homeserver URL — e.g. 'https://chat.staging.zenifytrip.com'
  final String matrixHomeserver;

  /// Chat-manager service base URL
  final String chatManagerBaseUrl;

  /// Matrix server name (domain only, no scheme)
  final String serverName;

  final int connectTimeout;
  final int receiveTimeout;
  final int sendTimeout;
  final bool enableLogging;
  final bool enableSSLPinning;
  final List<String>? allowedSSLFingerprints;

  const ZtEnvironmentConfig({
    required this.environment,
    required this.baseUrl,
    required this.apiVersion,
    required this.matrixHomeserver,
    required this.chatManagerBaseUrl,
    required this.serverName,
    required this.connectTimeout,
    required this.receiveTimeout,
    required this.sendTimeout,
    required this.enableLogging,
    required this.enableSSLPinning,
    required this.allowedSSLFingerprints,
  });

  // ── Named constructors ────────────────────────────────────────────────────

  /// Staging environment — Matrix URLs point to staging servers.
  ///
  /// ```dart
  /// ZtEnvironmentConfig.staging(baseUrl: backend.apiBaseUrl)
  /// ```
  factory ZtEnvironmentConfig.staging({
    required String baseUrl,
    String apiVersion = '',
    int connectTimeout = 20000,
    int receiveTimeout = 20000,
    int sendTimeout = 20000,
    bool enableLogging = true,
    bool enableSSLPinning = false,
    List<String>? allowedSSLFingerprints,
  }) =>
      ZtEnvironmentConfig(
        environment: ZtEnvironment.staging,
        baseUrl: baseUrl,
        apiVersion: apiVersion,
        matrixHomeserver: 'https://chat.staging.zenifytrip.com',
        chatManagerBaseUrl: 'https://chat-manager.staging.zenifytrip.com',
        serverName: 'chat.staging.zenifytrip.com',
        connectTimeout: connectTimeout,
        receiveTimeout: receiveTimeout,
        sendTimeout: sendTimeout,
        enableLogging: enableLogging,
        enableSSLPinning: enableSSLPinning,
        allowedSSLFingerprints: allowedSSLFingerprints,
      );

  /// Production environment — Matrix URLs point to production servers.
  ///
  /// ```dart
  /// ZtEnvironmentConfig.production(baseUrl: backend.apiBaseUrl)
  /// ```
  factory ZtEnvironmentConfig.production({
    required String baseUrl,
    String apiVersion = '',
    int connectTimeout = 20000,
    int receiveTimeout = 20000,
    int sendTimeout = 20000,
    bool enableLogging = false,
    bool enableSSLPinning = false,
    List<String>? allowedSSLFingerprints,
  }) =>
      ZtEnvironmentConfig(
        environment: ZtEnvironment.production,
        baseUrl: baseUrl,
        apiVersion: apiVersion,
        matrixHomeserver: 'https://chat.zenifytrip.com',
        chatManagerBaseUrl: 'https://chat-manager.zenifytrip.com',
        serverName: 'chat.zenifytrip.com',
        connectTimeout: connectTimeout,
        receiveTimeout: receiveTimeout,
        sendTimeout: sendTimeout,
        enableLogging: enableLogging,
        enableSSLPinning: enableSSLPinning,
        allowedSSLFingerprints: allowedSSLFingerprints,
      );

  /// Development environment — customize URLs freely.
  factory ZtEnvironmentConfig.development({
    required String baseUrl,
    required String matrixHomeserver,
    required String chatManagerBaseUrl,
    required String serverName,
    String apiVersion = '',
    int connectTimeout = 30000,
    int receiveTimeout = 30000,
    int sendTimeout = 30000,
    bool enableLogging = true,
    bool enableSSLPinning = false,
    List<String>? allowedSSLFingerprints,
  }) =>
      ZtEnvironmentConfig(
        environment: ZtEnvironment.development,
        baseUrl: baseUrl,
        apiVersion: apiVersion,
        matrixHomeserver: matrixHomeserver,
        chatManagerBaseUrl: chatManagerBaseUrl,
        serverName: serverName,
        connectTimeout: connectTimeout,
        receiveTimeout: receiveTimeout,
        sendTimeout: sendTimeout,
        enableLogging: enableLogging,
        enableSSLPinning: enableSSLPinning,
        allowedSSLFingerprints: allowedSSLFingerprints,
      );

  // ── Helper ────────────────────────────────────────────────────────────────

  /// Build the correct config from a [ZtEnvironment] value — useful when
  /// the environment is determined at runtime.
  ///
  /// ```dart
  /// final env = isProduction
  ///     ? ZtEnvironment.production
  ///     : ZtEnvironment.staging;
  ///
  /// ZtEnvironmentConfig.fromEnvironment(env, baseUrl: backend.apiBaseUrl)
  /// ```
  factory ZtEnvironmentConfig.fromEnvironment(
    ZtEnvironment environment, {
    required String baseUrl,
    String apiVersion = '',
  }) {
    switch (environment) {
      case ZtEnvironment.production:
        return ZtEnvironmentConfig.production(
          baseUrl: baseUrl,
          apiVersion: apiVersion,
        );
      case ZtEnvironment.staging:
        return ZtEnvironmentConfig.staging(
          baseUrl: baseUrl,
          apiVersion: apiVersion,
        );
      case ZtEnvironment.development:
        throw ArgumentError(
          'Use ZtEnvironmentConfig.development(...) directly — '
          'development requires explicit Matrix URLs.',
        );
    }
  }

  @override
  String toString() => 'ZtEnvironmentConfig('
      'env=$environment, '
      'baseUrl=$baseUrl, '
      'matrix=$matrixHomeserver)';
}
