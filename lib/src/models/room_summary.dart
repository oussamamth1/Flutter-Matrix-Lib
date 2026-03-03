import 'package:flutter/foundation.dart';
import 'package:matrix/matrix.dart';
import 'package:zt_lib_chat/src/matrix/contact_avatar_cache.dart';

/// Lightweight, immutable snapshot of a Matrix room.
///
/// Renamed [ChatRoomSummary] (not [RoomSummary]) to avoid clashing with
/// `package:matrix_api_lite/src/model/room_summary.dart` which the
/// Matrix SDK exposes under the same name.
///
/// UI and Riverpod notifiers work with this model — they never import
/// the raw `matrix` package [Room] type directly.
class ChatRoomSummary {
  final String id;
  final String displayName;
  final String? avatarUrl;
  final String? lastMessage;
  final String? lastSenderId;
  final DateTime? lastMessageTime;
  final int unreadCount;
  final bool isDirect;
  final bool isEncrypted;

  const ChatRoomSummary({
    required this.id,
    required this.displayName,
    this.avatarUrl,
    this.lastMessage,
    this.lastSenderId,
    this.lastMessageTime,
    this.unreadCount = 0,
    this.isDirect = false,
    this.isEncrypted = false,
  });

  // ── Factory ──────────────────────────────────────────────────────────────────
factory ChatRoomSummary.fromRoom(Room room) {
    final lastEvent = room.lastEvent;
    final lastMsg = _formatLastMessage(lastEvent);

    // For DMs, prefer the other participant's avatar over the room avatar
    // (DM rooms rarely have a room-level avatar set)
    final avatarUrl = _resolveAvatarUrl(room);
    final resolvedName = _resolveDisplayName(room);

    return ChatRoomSummary(
      id: room.id,
      displayName: resolvedName,
      avatarUrl: avatarUrl,
      lastMessage: lastMsg,
      lastSenderId: lastEvent?.senderId,
      lastMessageTime: lastEvent?.originServerTs,
      unreadCount: room.notificationCount,
      isDirect: room.isDirectChat,
      isEncrypted: room.encrypted,
    );
  }

  static String _resolveDisplayName(Room room) {
    final baseName = room.getLocalizedDisplayname();

    if (!room.isDirectChat) {
      return baseName;
    }

    final otherUserId = room.directChatMatrixID;
    if (otherUserId != null) {
      final cachedName = ContactAvatarCache.instance.getName(otherUserId);
      if (cachedName != null && cachedName.trim().isNotEmpty) {
        return cachedName;
      }
    }

    return baseName;
  }
static String? _resolveAvatarUrl(Room room) {
    if (room.avatar != null) return room.avatar.toString();

    if (room.isDirectChat) {
      final otherUserId = room.directChatMatrixID;
      debugPrint('[RoomSummary] isDirect=${room.isDirectChat} '
          'directChatMatrixID=$otherUserId '
          'roomName=${room.getLocalizedDisplayname()}');

      if (otherUserId != null) {
        final cached = ContactAvatarCache.instance.get(otherUserId);
        debugPrint('[RoomSummary] cache lookup for $otherUserId → $cached');
        if (cached != null) return cached;
      }
    }

    return null;
  }
  static String? _formatLastMessage(Event? event) {
    if (event == null) return null;

    switch (event.type) {
      case EventTypes.Message:
        final msgtype = event.content['msgtype'] as String?;
        switch (msgtype) {
          case MessageTypes.Text:
          case MessageTypes.Notice:
            final newContent =
                event.content['m.new_content'] as Map<String, dynamic>?;
            return (newContent?['body'] ?? event.body) as String?;
          case MessageTypes.Image:
            return '📷 Image';
          case MessageTypes.Video:
            return '🎥 Video';
          case MessageTypes.Audio:
            return '🎵 Audio';
          case MessageTypes.File:
            return '📎 File';
          default:
            return event.body;
        }
      case EventTypes.Sticker:
        return '🎉 Sticker';
      case EventTypes.Encryption:
        return '🔒 Encryption enabled';
      case 'm.room.member':
        return null;
      default:
        return null;
    }
  }

  // ── Equality & copy ──────────────────────────────────────────────────────────

  ChatRoomSummary copyWith({
    String? displayName,
    String? avatarUrl,
    String? lastMessage,
    String? lastSenderId,
    DateTime? lastMessageTime,
    int? unreadCount,
    bool? isDirect,
    bool? isEncrypted,
  }) =>
      ChatRoomSummary(
        id: id,
        displayName: displayName ?? this.displayName,
        avatarUrl: avatarUrl ?? this.avatarUrl,
        lastMessage: lastMessage ?? this.lastMessage,
        lastSenderId: lastSenderId ?? this.lastSenderId,
        lastMessageTime: lastMessageTime ?? this.lastMessageTime,
        unreadCount: unreadCount ?? this.unreadCount,
        isDirect: isDirect ?? this.isDirect,
        isEncrypted: isEncrypted ?? this.isEncrypted,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChatRoomSummary &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          displayName == other.displayName &&
          avatarUrl == other.avatarUrl &&
          lastMessage == other.lastMessage &&
          lastMessageTime == other.lastMessageTime &&
          unreadCount == other.unreadCount;

  @override
  int get hashCode => Object.hash(
        id,
        displayName,
        avatarUrl,
        lastMessage,
        lastMessageTime,
        unreadCount,
      );

  @override
  String toString() => 'ChatRoomSummary(id=$id, name=$displayName, '
      'unread=$unreadCount, direct=$isDirect)';
}
