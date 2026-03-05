import 'package:get_it/get_it.dart';
import 'package:zt_lib_chat/src/api/matrix_ensure_api.dart';
import 'package:zt_lib_chat/src/auth/auth_service.dart';
import 'package:zt_lib_chat/src/auth/token_storage.dart';
import 'package:zt_lib_chat/src/chat/providers/chat_provider_interface.dart';
import 'package:zt_lib_chat/src/config/zt_chat_config.dart';
import 'package:zt_lib_chat/src/internal/environment_resolver.dart';
import 'package:zt_lib_chat/src/internal/logging.dart';
import 'package:zt_lib_chat/src/matrix/matrix_client_service.dart';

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

      // ── 4. Boot via ChatProviderInterface ──────────────────────────────────
      // ✅ Use the interface instead of calling MatrixClientService directly.
      // This ensures MatrixChatProvider.init() clears stale timelines/controllers
      // before booting the Matrix client on re-login.
      final ok = await GetIt.I<ChatProviderInterface>().init();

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

      // ✅ Logout through the interface so timelines/streams are also torn down
      await GetIt.I<ChatProviderInterface>().logout();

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
      apiVersion: '',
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
