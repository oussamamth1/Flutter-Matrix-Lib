// lib/src/chat/abstractions/chat_room.dart
import 'package:zt_lib_chat/src/chat/abstractions/chat_message.dart';

class ChatRoom {
  final String id;
  final String name;
  final String? avatarUrl;
  final bool isDirect;
  final bool isEncrypted;
  final int unreadCount;
  final ChatMessage? lastMessage;
  final DateTime? lastActivity;

  const ChatRoom({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.isDirect = false,
    this.isEncrypted = false,
    this.unreadCount = 0,
    this.lastMessage,
    this.lastActivity,
  });

  // ── Helpers ────────────────────────────────────────────

  /// Convenience getter — same as [lastActivity], matches the old
  /// ChatRoomSummary.lastMessageTime field used in [RoomListTile].
  DateTime? get lastMessageTime => lastActivity;
}
