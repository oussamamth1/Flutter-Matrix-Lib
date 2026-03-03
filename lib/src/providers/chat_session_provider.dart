import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zt_lib_chat/src/auth/auth_service.dart';
import 'package:zt_lib_chat/src/auth/token_storage.dart';
import 'package:zt_lib_chat/src/config/zt_chat_config.dart';
import 'package:zt_lib_chat/src/internal/environment_resolver.dart';
import 'package:zt_lib_chat/src/internal/logging.dart';
import 'package:zt_lib_chat/src/matrix/matrix_client_service.dart';
import 'package:zt_lib_chat/src/providers/chat_session_state.dart';
import 'package:zt_lib_chat/src/session/chat_session.dart';

// ── Config provider ───────────────────────────────────────────────────────────

/// Holds the [ZtChatConfig] injected by the host app.
///
/// Must be overridden via [ProviderScope] before any other chat provider
/// is read:
/// ```dart
/// ProviderScope(
///   overrides: [
///     ztChatConfigProvider.overrideWithValue(chatConfig),
///   ],
///   child: MyApp(),
/// )
/// ```
final ztChatConfigProvider = Provider<ZtChatConfig>(
  (ref) => throw UnimplementedError(
    '\n'
    '┌─ [zt_lib_chat] ztChatConfigProvider not provided ──────────────────┐\n'
    '│  Wrap your app with a ProviderScope override:                       \n'
    '│                                                                      \n'
    '│  ProviderScope(                                                      \n'
    '│    overrides: [                                                      \n'
    '│      ztChatConfigProvider.overrideWithValue(chatConfig),            \n'
    '│    ],                                                                \n'
    '│    child: ...,                                                       \n'
    '│  )                                                                   \n'
    '└────────────────────────────────────────────────────────────────────┘',
  ),
);

// ── Notifier ──────────────────────────────────────────────────────────────────

/// Manages the [ChatSession] lifecycle via Riverpod.
///
/// Trigger initialization after login:
/// ```dart
/// ref.read(chatSessionProvider.notifier).initialize();
/// ```
///
/// Watch state to gate chat UI:
/// ```dart
/// final session = ref.watch(chatSessionProvider);
/// if (session.isReady) return RoomListScreen();
/// ```
class ChatSessionNotifier extends StateNotifier<ChatSessionState> {
  final Ref _ref;

  ChatSessionNotifier(this._ref) : super(const ChatSessionState());

  Future<void> initialize() async {
    if (state.isReady || state.isInitializing) return;

    state = const ChatSessionState(status: ChatSessionStatus.initializing);

    try {
      final config = _ref.read(ztChatConfigProvider);

      if (config.environmentMappings != null) {
        MatrixEnvironmentResolver.register(config.environmentMappings!);
      }

      final userId = await config.getUserId();
      final displayName = await config.getDisplayName?.call();

      chatLog('[ChatSessionNotifier] initializing userId=$userId');

      final ok = await ChatSession.ensureReady(
        config: config,
        userId: userId,
        displayName: displayName,
      );

      state = ChatSessionState(
        status: ok ? ChatSessionStatus.ready : ChatSessionStatus.error,
        error: ok ? null : 'Matrix init returned false',
      );

      chatLog('[ChatSessionNotifier] status=${state.status}');
    } catch (e, st) {
      chatLog('[ChatSessionNotifier] error: $e');
      state = ChatSessionState(
        status: ChatSessionStatus.error,
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<void> retry() async {
    ChatSession.reset();
    state = const ChatSessionState(status: ChatSessionStatus.idle);
    await initialize();
  }

  Future<void> logout() async {
    chatLog('[ChatSessionNotifier] logout');
    await MatrixClientService().reset();
    await AuthService.logout();
    await TokenStorage().clearAll();
    ChatSession.reset();
    state = const ChatSessionState(status: ChatSessionStatus.idle);
  }
}

// ── Provider ──────────────────────────────────────────────────────────────────

final chatSessionProvider =
    StateNotifierProvider<ChatSessionNotifier, ChatSessionState>(
  (ref) => ChatSessionNotifier(ref),
);
