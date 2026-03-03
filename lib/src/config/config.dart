import 'package:dio/dio.dart';
import 'package:zt_lib_chat/src/config/zt_environment_config.dart';

/// The host app's DioClient contract.
///
/// We define only what the lib needs from it — the host app's DioClient
/// implements this automatically via its existing fields.
///
/// ```dart
/// // In your host app, DioClient already has these — nothing to add.
/// class DioClient implements ZtDioClient { ... }
/// ```
abstract class ZtDioClient {
  /// The raw Dio instance (with auth interceptors already wired).
  Dio get dio;

  /// The token service — used to read the current access token.
  ZtTokenService get tokenService;
}

/// What the lib needs from the host app's TokenService.
abstract class ZtTokenService {
  Future<String?> getAccessToken();
}

/// The single configuration object the host app passes to [ZtChat.init].
///
/// ## Example
/// ```dart
/// final chatConfig = ZtChatConfig(
///   dioClient: dioClient,          // your existing DioClient
///   environmentConfig: ZtEnvironmentConfig(
///     environment: ZtEnvironment.staging,
///     baseUrl: backend.apiBaseUrl,
///     apiVersion: 'api',
///     connectTimeout: 20000,
///     receiveTimeout: 20000,
///     sendTimeout: 20000,
///     enableLogging: true,
///     enableSSLPinning: false,
///     allowedSSLFingerprints: null,
///   ),
///   backendKey: 'staging',
///   environmentMappings: {
///     'staging':             'staging',
///     'backendZenifyTrip':   'zenifytrip',
///     'backendSunshine':     'sunshine',
///     'backendTunisiePromo': 'tunisiepromo',
///   },
///   getUserId:      () async => authState.userId!,
///   getDisplayName: () async => 'Alice Smith',   // optional
/// );
/// ```
class ZtChatConfig {
  // ── Networking ──────────────────────────────────────────────────────────────

  /// The host app's DioClient.
  ///
  /// - `dioClient.dio` is used for backend calls (e.g. `/matrix/ensure`)
  /// - `dioClient.tokenService.getAccessToken()` provides the Bearer token
  ///
  /// This is the same DioClient you already create in your app:
  /// ```dart
  /// final dioClient = layer.DioClient(
  ///   config: config,
  ///   tokenService: tokenService,
  ///   connectivityService: connectivityService,
  ///   dio: customDio,
  /// );
  /// ```
  final ZtDioClient dioClient;

  // ── Environment ─────────────────────────────────────────────────────────────

  /// Host-app environment config (base URL, timeouts, SSL, etc.)
  final ZtEnvironmentConfig environmentConfig;

  /// Identifies which Matrix environment to connect to.
  ///
  /// Must exist in [environmentMappings] or be pre-registered via
  /// `MatrixEnvironmentResolver.register(...)` before calling `ZtChat.init`.
  final String backendKey;

  /// Dynamic `backendKey → matrixEnvironment` mappings.
  ///
  /// Registered into `MatrixEnvironmentResolver` automatically on `ZtChat.init`.
  /// ```dart
  /// environmentMappings: {
  ///   'staging':             'staging',
  ///   'backendZenifyTrip':   'zenifytrip',
  ///   'backendSunshine':     'sunshine',
  ///   'backendTunisiePromo': 'tunisiepromo',
  /// },
  /// ```
  final Map<String, String>? environmentMappings;

  // ── Identity callbacks ───────────────────────────────────────────────────────

  /// Returns the current app user's ID (UUID / email / etc.)
  ///
  /// Called once during `ZtChat.init`. Persisted for session change detection.
  final Future<String> Function() getUserId;

  /// Returns the display name to register on the Matrix homeserver.
  ///
  /// Return `null` to skip updating the Matrix profile.
  final Future<String?> Function()? getDisplayName;

  // ── Constructor ──────────────────────────────────────────────────────────────

  const ZtChatConfig({
    required this.dioClient,
    required this.environmentConfig,
    required this.backendKey,
    required this.getUserId,
    this.environmentMappings,
    this.getDisplayName,
  });
}
