library zt_lib_chat;

// ── Facade ────────────────────────────────────────────────────────────────────
export 'src/zt_chat.dart';

// ── Config ────────────────────────────────────────────────────────────────────
export 'src/config/zt_chat_config.dart';
export 'src/config/zt_environment_config.dart';

// ── Auth ──────────────────────────────────────────────────────────────────────
export 'src/auth/token_storage.dart' show TokenStorage, MatrixSession;
export 'src/auth/auth_service.dart' show AuthService;

// ── Session ───────────────────────────────────────────────────────────────────
export 'src/session/chat_session.dart' show ChatSession;
export 'src/session/chat_identity_helper.dart' show ChatIdentityHelper;

// ── Environment resolver ──────────────────────────────────────────────────────
export 'src/internal/environment_resolver.dart' show MatrixEnvironmentResolver;

// ── Models ────────────────────────────────────────────────────────────────────
export 'src/models/room_summary.dart' show ChatRoomSummary;

// ── Matrix ────────────────────────────────────────────────────────────────────
export 'src/matrix/matrix_client_service.dart' show MatrixClientService;
export 'src/matrix/matrix_initializer.dart'
    show MatrixInitException, MatrixInitFailureType;

// ── Riverpod providers ────────────────────────────────────────────────────────
// State types come ONLY from chat_session_state.dart
export 'src/providers/chat_session_state.dart'
    show ChatSessionState, ChatSessionStatus;

// Provider symbols come ONLY from their own files
// chat_session_provider.dart re-imports state internally — that is fine,
// but we only export the provider/notifier names here, never the state types,
// so there is exactly one export path for every public symbol.
export 'src/providers/chat_session_provider.dart'
    show ztChatConfigProvider, chatSessionProvider, ChatSessionNotifier;
export 'src/providers/room_list_provider.dart'
    show roomListProvider, RoomListNotifier, RoomListState, totalUnreadProvider;
export 'src/providers/matrix_client_provider.dart'
    show matrixClientProvider, rawMatrixClientProvider;

// ── UI ────────────────────────────────────────────────────────────────────────
export 'src/ui/rooms/room_list_screen.dart' show RoomListScreen;
export 'src/ui/rooms/room_list_tile.dart' show RoomListTile;
export 'src/ui/rooms/room_avatar.dart' show RoomAvatar;
export 'src/ui/rooms/timestamp_formatter.dart' show TimestampFormatter;
export 'src/ui/chat/chat_room_screen.dart' show ChatRoomScreen;

