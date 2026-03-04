import 'package:dio/dio.dart';
import 'package:zt_lib_chat/src/config/zt_environment_config.dart';

// ── Contracts ─────────────────────────────────────────────────────────────────

/// What the lib needs from the host app's DioClient.
///
/// Your existing DioClient satisfies this with one line:
/// ```dart
/// class DioClient implements ZtDioClient { ... }  // already has .dio
/// ```
///
/// The [dio] instance is used ONLY for the single backend call
/// `POST /matrix/ensure` — to provision the Matrix account.
/// It carries your main-app auth token automatically via your
/// existing interceptors.
///
/// Matrix protocol traffic NEVER goes through this Dio instance.
/// The Matrix SDK uses its own token stored separately in [TokenStorage].
abstract class ZtDioClient {
  /// The host app's Dio instance — with your auth interceptors already wired.
  /// Used only for `POST /matrix/ensure`.
  Dio get dio;
}

// ── Config ────────────────────────────────────────────────────────────────────

/// The single object the host app passes to configure zt_lib_chat.
///
/// ## Token flow — two completely separate tokens
///
/// ```
/// Main-app token  →  lives in your DioClient interceptors
///                 →  sent automatically on POST /matrix/ensure
///                 →  never stored or read by zt_lib_chat after that
///
/// Matrix token    →  returned by /matrix/ensure response
///                 →  stored in TokenStorage (ztchat_matrix_* keys)
///                 →  used by Matrix SDK for all Matrix protocol calls
///                 →  refreshed independently via device rotation
/// ```
///
/// ## Example
/// ```dart
/// final chatConfig = ZtChatConfig(
///   dioClient: ZtDioClientAdapter(dioClient),   // wrap your DioClient
///   environmentConfig: ZtEnvironmentConfig(
///     environment: ZtEnvironment.staging,
///     baseUrl: config.baseUrl,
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
///   getDisplayName: () async => 'Alice Smith',
/// );
/// ```
class ZtChatConfig {
  /// The host app's DioClient — wrapped in [ZtDioClientAdapter].
  ///
  /// The lib calls `dioClient.dio.post('/matrix/ensure', ...)` exactly once
  /// per session. Your DioClient's auth interceptor attaches the main-app
  /// token automatically — the lib never reads or stores it.
  final ZtDioClient dioClient;

  /// Host-app environment config (base URL, timeouts, SSL, etc.)
  final ZtEnvironmentConfig environmentConfig;

  /// Identifies which Matrix environment to connect to.
  final String backendKey;

  /// Dynamic backendKey → matrixEnvironment mappings.
  final Map<String, String>? environmentMappings;

  /// Returns the current app user's ID (UUID / email / etc.)
  final Future<String> Function() getUserId;

  /// Returns the display name to register on the Matrix homeserver.
  /// Return null to skip updating the Matrix profile.
  final Future<String?> Function()? getDisplayName;

  /// Number of messages fetched per page during initial load and lazy loading.
  /// Defaults to 20.
  final int historyCount;
  final int historyRoomCount;

  /// How many pixels from the top of the list triggers loading older messages.
  /// Defaults to 300.
  final double loadMoreThreshold;

  const ZtChatConfig({
    required this.dioClient,
    required this.environmentConfig,
    required this.backendKey,
    required this.getUserId,
    this.environmentMappings,
    this.getDisplayName,
    this.historyCount = 20,
    this.loadMoreThreshold = 300,
    this.historyRoomCount = 5,
  });
}

// ── Adapter ───────────────────────────────────────────────────────────────────

/// Wraps any object that exposes a [Dio] getter.
///
/// Use this in the host app so you never need to modify your DioClient:
///
/// ```dart
/// // In your host app — zero changes to DioClient:
/// final chatConfig = ZtChatConfig(
///   dioClient: ZtDioClientAdapter(dioClient),
///   ...
/// );
/// ```
class ZtDioClientAdapter implements ZtDioClient {
  final Dio _dio;

  /// Pass the raw Dio instance from your DioClient:
  /// ```dart
  /// ZtDioClientAdapter(dioClient.dio)
  /// ```
  ZtDioClientAdapter(this._dio);

  @override
  Dio get dio => _dio;
}
