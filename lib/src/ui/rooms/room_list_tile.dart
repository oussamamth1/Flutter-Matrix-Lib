import 'package:flutter/material.dart';
import 'package:zt_lib_chat/src/chat/abstractions/chat_room.dart';
import 'package:zt_lib_chat/src/models/room_summary.dart';
import 'package:zt_lib_chat/src/ui/rooms/room_avatar.dart';
import 'package:zt_lib_chat/src/ui/rooms/timestamp_formatter.dart';

/// A single room tile in [RoomListScreen].
///
/// Displays:
/// - Room avatar (with DM / group fallback)
/// - Room display name
/// - Last message preview
/// - Timestamp (relative — '2 min ago', 'Yesterday', etc.)
/// - Unread count badge
/// - Encryption indicator
///
/// Fully customizable via [RoomListScreen.tileBuilder] if the
/// default style doesn't match your app.
class RoomListTile extends StatelessWidget {
  final ChatRoom room;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const RoomListTile({
    super.key,
    required this.room,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final hasUnread = room.unreadCount > 0;

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            // ── Avatar ───────────────────────────────────────────────────────
            RoomAvatar(
              avatarUrl: room.avatarUrl,
              displayName: room.name,
              isDirect: room.isDirect,
              size: 48,
            ),

            const SizedBox(width: 12),

            // ── Content ──────────────────────────────────────────────────────
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Name row
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                room.name,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: hasUnread
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (room.isEncrypted) ...[
                              const SizedBox(width: 4),
                              Icon(
                                Icons.lock_rounded,
                                size: 12,
                                color: colors.onSurfaceVariant.withOpacity(0.5),
                              ),
                            ],
                          ],
                        ),
                      ),

                      // Timestamp
                      if (room.lastMessageTime != null) ...[
                        const SizedBox(width: 8),
                        Text(
                          TimestampFormatter.format(room.lastMessageTime!),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: hasUnread
                                ? colors.primary
                                : colors.onSurfaceVariant,
                            fontWeight:
                                hasUnread ? FontWeight.w600 : FontWeight.normal,
                          ),
                        ),
                      ],
                    ],
                  ),

                  const SizedBox(height: 3),

                  // Last message row
                  Row(
                    children: [
                      // Last message preview
                      Expanded(
                        child: Text(
                          room.lastMessage?.body ?? 'No messages yet',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: hasUnread
                                ? colors.onSurface
                                : colors.onSurfaceVariant,
                            fontWeight:
                                hasUnread ? FontWeight.w500 : FontWeight.normal,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),

                      // Unread badge
                      if (hasUnread) ...[
                        const SizedBox(width: 8),
                        _UnreadBadge(
                          count: room.unreadCount,
                          color: colors.primary,
                          onText: colors.onPrimary,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Unread badge ──────────────────────────────────────────────────────────────

class _UnreadBadge extends StatelessWidget {
  final int count;
  final Color color;
  final Color onText;

  const _UnreadBadge({
    required this.count,
    required this.color,
    required this.onText,
  });

  @override
  Widget build(BuildContext context) {
    final label = count > 99 ? '99+' : count.toString();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: onText,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
