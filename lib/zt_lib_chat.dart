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

// ── Abstractions ──────────────────────────────────────────────────────────────
export 'src/chat/abstractions/chat_message.dart'
    show ChatMessage, ChatMessageType, ChatMessageStatus;
export 'src/chat/abstractions/chat_room.dart' show ChatRoom;
export 'src/chat/providers/chat_provider_interface.dart'
    show ChatProviderInterface;
// ── Abstractions ──────────────────────────────────────────────────────────────
export 'src/chat/abstractions/chat_message.dart'
    show ChatMessage, ChatMessageType, ChatMessageStatus;
export 'src/chat/abstractions/chat_room.dart' show ChatRoom;
// ── Chat providers ────────────────────────────────────────────────────────────
export 'src/chat/providers/matrix_chat_provider.dart' show MatrixChatProvider;
export 'src/chat/providers/firebase_chat_provider.dart'
    show FirebaseChatProvider;

// ── Room creation ─────────────────────────────────────────────────────────────
export 'src/matrix/room_creator.dart' show RoomCreator, RoomCreationException;

// ── Matrix ────────────────────────────────────────────────────────────────────
export 'src/matrix/matrix_client_service.dart' show MatrixClientService;
export 'src/matrix/matrix_initializer.dart'
    show MatrixInitException, MatrixInitFailureType;

// ── Riverpod providers ────────────────────────────────────────────────────────
export 'src/providers/chat_session_state.dart'
    show ChatSessionState, ChatSessionStatus;
export 'src/providers/chat_session_provider.dart'
    show ztChatConfigProvider, chatSessionProvider, ChatSessionNotifier;
export 'src/providers/room_list_provider.dart'
    show roomListProvider, RoomListNotifier, RoomListState, totalUnreadProvider;
export 'src/providers/matrix_client_provider.dart'
    show matrixClientProvider, rawMatrixClientProvider;
export 'src/providers/chat_config_provider.dart'
    show chatConfigProvider, ChatConfig;

// ── UI ────────────────────────────────────────────────────────────────────────
export 'src/ui/rooms/room_list_screen.dart' show RoomListScreen;
export 'src/ui/rooms/room_list_tile.dart' show RoomListTile;
export 'src/ui/rooms/room_avatar.dart' show RoomAvatar;
export 'src/ui/rooms/timestamp_formatter.dart' show TimestampFormatter;
export 'src/ui/chat/chat_room_screen.dart' show ChatRoomScreen;
export 'src/ui/chat/message_bubble.dart' show MessageBubble, AudioMessageWidget;
