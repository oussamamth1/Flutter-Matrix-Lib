// lib/src/chat/abstractions/chat_room.dart
import 'package:zt_lib_chat/src/chat/abstractions/chat_message.dart';

class ChatRoom {
  final String id;
  final String name;
  final String? avatarUrl;
  final bool isDirect;
  final int unreadCount;
  final ChatMessage? lastMessage;
  final DateTime? lastActivity;

  const ChatRoom({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.isDirect = false,
    this.unreadCount = 0,
    this.lastMessage,
    this.lastActivity,
  });
}
