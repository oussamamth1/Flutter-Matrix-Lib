// lib/src/chat/abstractions/providers/chat_provider_interface.dart
import 'package:zt_lib_chat/src/chat/abstractions/chat_message.dart';
import 'package:zt_lib_chat/src/chat/abstractions/chat_room.dart';

abstract class ChatProviderInterface {
  // ── Lifecycle ──────────────────────────────────────────

  Future<bool> init();
  Future<void> dispose();

  // ── Rooms ──────────────────────────────────────────────

  /// Synchronous snapshot — use [roomsStream] for live updates.
  List<ChatRoom> getRooms();

  /// Get or create a DM room with [userId].
  Future<String?> getOrCreateRoom({
    required String userId,
    required String displayName,
    String? avatarUrl,
  });

  /// Mark all messages in [roomId] as read.
  Future<void> markRoomAsRead(String roomId);

  // ── Messages ───────────────────────────────────────────

  /// Initial load — returns [limit] most recent messages.
  Future<List<ChatMessage>> loadMessages(
    String roomId, {
    int limit = 20,
  });
  Future<String> downloadAudio(
    String roomId,
    String messageId,
  );
  /// Load older messages (pagination).
  /// Implementations push updates via [messagesStream].
  Future<void> loadMoreHistory(
    String roomId, {
    int limit = 20,
  });

  /// Send a plain text message.
  /// Pass [replyToId] to reply, [editOfId] to edit an existing message.
  Future<String?> sendText(
    String roomId,
    String text, {
    String? replyToId,
    String? editOfId,
  });

  /// Send an audio file from [filePath].
  /// Pass [replyToId] to send as a reply.
  Future<String?> sendAudio(
    String roomId,
    String filePath, {
    String? replyToId,
  });

  /// Edit an existing message in-place.
  Future<String?> sendEdit(
    String roomId,
    String messageId,
    String newText,
  );

  /// Delete (redact/soft-delete) a message.
  Future<void> deleteMessage(
    String roomId,
    String messageId, {
    String? reason,
  });

  // ── Realtime streams ───────────────────────────────────

  /// Live stream of messages for [roomId].
  /// Emits the full updated list on every change.
  Stream<List<ChatMessage>> messagesStream(String roomId);

  /// Live stream of all rooms.
  /// Emits the full updated list on every sync/change.
  Stream<List<ChatRoom>> roomsStream();

  // ── Current user ───────────────────────────────────────

  /// The ID of the currently authenticated user.
  /// Used by the UI to determine [ChatMessage.isMe()].
  String? get currentUserId;
/// Full logout — tears down the session, clears credentials.
  Future<void> logout();
}
