import 'package:zt_lib_chat/src/auth/auth_service.dart';
import 'package:zt_lib_chat/src/auth/token_storage.dart';
import 'package:zt_lib_chat/src/config/zt_chat_config.dart';
import 'package:zt_lib_chat/src/internal/environment_resolver.dart';
import 'package:zt_lib_chat/src/internal/logging.dart';
import 'package:zt_lib_chat/src/matrix/matrix_client_service.dart';
import 'package:zt_lib_chat/src/session/chat_session.dart';

/// Top-level facade for **zt_lib_chat**.
///
/// The host app interacts with the library through this class and the
/// Riverpod providers. Everything else is internal.
///
/// ## Typical flow
///
/// ### 1. Wrap your app (or chat subtree) with ProviderScope
/// ```dart
/// ProviderScope(
///   overrides: [
///     ztChatConfigProvider.overrideWithValue(
///       ZtChatConfig(
///         dioClient: dioClient,
///         environmentConfig: ZtEnvironmentConfig(...),
///         backendKey: 'staging',
///         environmentMappings: {
///           'staging':           'staging',
///           'backendZenifyTrip': 'zenifytrip',
///         },
///         getUserId:      () async => authState.userId!,
///         getDisplayName: () async => 'Alice Smith',
///       ),
///     ),
///   ],
///   child: MyApp(),
/// )
/// ```
///
/// ### 2. Trigger init after login
/// ```dart
/// // In your auth BlocListener / state listener:
/// ref.read(chatSessionProvider.notifier).initialize();
/// ```
///
/// ### 3. Navigate to the room list
/// ```dart
/// RoomListScreen(
///   onRoomTap: (room) => context.push('/chat/${room.id}'),
/// )
/// ```
///
/// ### 4. Logout
/// ```dart
/// await ZtChat.logout(ref);
/// ```
class ZtChat {
  ZtChat._();

  // ── Logout ────────────────────────────────────────────────────────────────────

  /// Full logout — tears down the Matrix client, clears all stored
  /// credentials, and resets session state.
  ///
  /// After calling this, call `ref.read(chatSessionProvider.notifier).initialize()`
  /// again when the next user logs in.
  ///
  /// Does NOT touch the host app's tokens — those are managed by your
  /// DioClient / TokenService.
  static Future<void> logout() async {
    chatLog('[ZtChat] logout');
    await MatrixClientService().reset();
    await AuthService.logout();
    await TokenStorage().clearAll();
    ChatSession.reset();
  }

  // ── Environment mappings ──────────────────────────────────────────────────────

  /// Register environment mappings globally before init.
  ///
  /// Alternative to passing them in [ZtChatConfig.environmentMappings].
  /// Useful when mappings are known at app startup before the config
  /// object is built.
  ///
  /// ```dart
  /// ZtChat.registerEnvironments({
  ///   'staging':             'staging',
  ///   'backendZenifyTrip':   'zenifytrip',
  ///   'backendSunshine':     'sunshine',
  ///   'backendTunisiePromo': 'tunisiepromo',
  /// });
  /// ```
  static void registerEnvironments(Map<String, String> mappings) {
    MatrixEnvironmentResolver.register(mappings);
  }

  // ── Debug helpers ─────────────────────────────────────────────────────────────

  /// Whether the Matrix client is currently initialized.
  static bool get isMatrixReady => MatrixClientService().isInitialized;

  /// Whether a complete Matrix session exists in storage.
  /// Returns true even if the client has not been booted yet.
  static Future<bool> get hasStoredSession async {
    final session = await TokenStorage().readMatrixSession();
    return session.isComplete;
  }

  /// All currently registered environment mappings.
  /// Useful for debugging.
  static Map<String, String> get registeredEnvironments =>
      MatrixEnvironmentResolver.all;

  /// Clear all data — nuclear option. Wipes tokens + session.
  /// Useful for development / testing.
  static Future<void> clearAll() async {
    await MatrixClientService().reset();
    await TokenStorage().clearAll();
    ChatSession.reset();
    MatrixEnvironmentResolver.clear();
    chatLog('[ZtChat] clearAll complete');
  }
}
