import 'package:zt_lib_chat/src/api/matrix_ensure_api.dart';
import 'package:zt_lib_chat/src/auth/auth_service.dart';
import 'package:zt_lib_chat/src/auth/token_storage.dart';
import 'package:zt_lib_chat/src/config/zt_chat_config.dart';
import 'package:zt_lib_chat/src/internal/environment_resolver.dart';
import 'package:zt_lib_chat/src/internal/logging.dart';
import 'package:zt_lib_chat/src/matrix/matrix_client_service.dart';

/// Orchestrates the full Matrix chat session lifecycle.
///
/// ## State machine
/// ```
///  cold start
///      │
///      ▼
///  ensureReady()
///      │
///      ├─ user/env changed? ──► logout + clearAll
///      │
///      ├─ no Matrix session? ──► POST /matrix/ensure ──► saveFromLoginResponse
///      │
///      └─ MatrixClientService.init()
///             ├─ ok  ──► _ready = true
///             └─ fail ──► _ready = false, rethrow
/// ```
class ChatSession {
  ChatSession._();

  static bool _initializing = false;
  static bool _ready = false;

  static bool get isReady => _ready;

  // ── Reset ─────────────────────────────────────────────────────────────────────

  static void reset() {
    _initializing = false;
    _ready = false;
    chatLog('[ChatSession] reset');
  }

  // ── ensureReady ───────────────────────────────────────────────────────────────

  /// Ensure the Matrix session is ready.
  ///
  /// - [config]      → injected [ZtChatConfig] from the host app
  /// - [userId]      → current app user ID
  /// - [displayName] → optional Matrix display name
  ///
  /// The main-app access token is NOT a parameter — it is attached
  /// automatically by the host app's Dio interceptors on the one
  /// backend call this method makes (POST /matrix/ensure).
  static Future<bool> ensureReady({
    required ZtChatConfig config,
    required String userId,
    String? displayName,
  }) async {
    // ── Already ready ──────────────────────────────────────────────────────────
    if (_ready) {
      chatLog('[ChatSession] already ready — skipping');
      return true;
    }

    // ── Concurrent call guard ──────────────────────────────────────────────────
    if (_initializing) {
      chatLog('[ChatSession] init in flight — waiting…');
      while (_initializing) {
        await Future.delayed(const Duration(milliseconds: 50));
      }
      return _ready;
    }

    _initializing = true;

    try {
      chatLog('[ChatSession] starting — userId=$userId '
          'backendKey=${config.backendKey}');

      final tokens = TokenStorage();
      final environment = MatrixEnvironmentResolver.resolve(config.backendKey);

      // ── 1. Detect user / environment change ────────────────────────────────
      await _handleSessionChange(
        tokens: tokens,
        newUserId: userId,
        newEnv: environment,
      );

      // ── 2. Persist app identity ────────────────────────────────────────────
      // Note: we do NOT store the main-app access token here.
      // It lives in the host app's DioClient and is never owned by this lib.
      await Future.wait([
        tokens.saveAppUserId(userId),
        tokens.saveMatrixEnvironment(environment),
      ]);

      // ── 3. Check existing Matrix session ───────────────────────────────────
      final session = await tokens.readMatrixSession();

      if (session.isIncomplete) {
        chatLog('[ChatSession] no Matrix session → calling /matrix/ensure');
        await _provisionMatrixAccount(
          config: config,
          environment: environment,
          userId: userId,
          displayName: displayName,
        );
      } else {
        chatLog(
            '[ChatSession] existing session found userId=${session.userId}');
      }

      // ── 4. Boot Matrix client ──────────────────────────────────────────────
      final matrix = MatrixClientService();
      final ok = await matrix.init();

      _ready = ok;
      chatLog('[ChatSession] init result: $ok');
      return ok;
    } catch (e, st) {
      _ready = false;
      chatLog('[ChatSession] error: $e\n$st');
      rethrow;
    } finally {
      _initializing = false;
    }
  }

  // ── Private helpers ───────────────────────────────────────────────────────────

  static Future<void> _handleSessionChange({
    required TokenStorage tokens,
    required String newUserId,
    required String newEnv,
  }) async {
    final storedUserId = await tokens.getAppUserId();
    final storedEnv = await tokens.getMatrixEnvironment();

    final userChanged = storedUserId != null && storedUserId != newUserId;
    final envChanged = storedEnv != null && storedEnv != newEnv;

    if (userChanged || envChanged) {
      chatLog('[ChatSession] change detected — '
          'user: $storedUserId → $newUserId | '
          'env: $storedEnv → $newEnv');

      await MatrixClientService().reset();
      await AuthService.logout();
      await tokens.clearAll();

      chatLog('[ChatSession] stale session cleared');
    }
  }

  static Future<void> _provisionMatrixAccount({
    required ZtChatConfig config,
    required String environment,
    required String userId,
    String? displayName,
  }) async {
    final loginResponse = await MatrixEnsureApi.fromParts(
      dio: config.dioClient.dio,
      baseUrl: config.environmentConfig.chatManagerBaseUrl,
      apiVersion:
          '', // chatManagerBaseUrl is the full base — no version segment
    ).ensure(
      environment: environment,
      uuid: userId,
      displayName: displayName,
    );

    await AuthService.saveFromLoginResponse(
      loginResponse,
      fallbackHomeserver: config.environmentConfig.matrixHomeserver,
    );
    chatLog('[ChatSession] Matrix credentials saved');
  }
}
