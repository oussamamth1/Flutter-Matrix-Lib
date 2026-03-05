import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:path_provider/path_provider.dart';
import 'package:zt_lib_chat/src/chat/abstractions/chat_message.dart';
import 'package:zt_lib_chat/src/chat/providers/chat_provider_interface.dart';

/// A single message bubble in the chat timeline.
class MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final String currentUserId;
  final String roomId;
  final bool isDirect;
  final VoidCallback onReply;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const MessageBubble({
    super.key,
    required this.message,
    required this.currentUserId,
    required this.roomId,
    this.isDirect = true,
    required this.onReply,
    this.onEdit,
    this.onDelete,
  });

  bool get _isMe => message.isMe(currentUserId);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    // Deleted message — show tombstone
    if (message.isDeleted) {
      return Align(
        alignment: _isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: EdgeInsets.only(
            top: 2,
            bottom: 2,
            left: _isMe ? 48 : 0,
            right: _isMe ? 0 : 48,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Text(
            'This message was deleted',
            style: TextStyle(
              fontSize: 13,
              fontStyle: FontStyle.italic,
              color: cs.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      onLongPress: () => _showOptions(context),
      child: Align(
        alignment: _isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: EdgeInsets.only(
            top: 2,
            bottom: 2,
            left: _isMe ? 48 : 0,
            right: _isMe ? 0 : 48,
          ),
          child: Column(
            crossAxisAlignment:
                _isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              // Sender name (group chats only)
              if (!_isMe && !isDirect)
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 2),
                  child: Text(
                    _senderDisplayName(),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _senderColor(message.senderId, cs),
                    ),
                  ),
                ),

              // Bubble
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: message.isAudio ? 10 : 14,
                  vertical: message.isAudio ? 8 : 10,
                ),
                decoration: BoxDecoration(
                  color: _isMe ? cs.primary : cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: Radius.circular(_isMe ? 18 : 4),
                    bottomRight: Radius.circular(_isMe ? 4 : 18),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Reply preview
                    if (message.hasReply) _replyPreview(cs),

                    // Body
                    if (message.isAudio)
                      AudioMessageWidget(
                        message: message,
                        isMe: _isMe,
                        // Download & decrypt via provider — works for both
                        // encrypted and plain Matrix rooms
                        onDownload: (messageId) =>
                            GetIt.I<ChatProviderInterface>()
                                .downloadAudio(roomId, messageId),
                      )
                    else
                      Text(
                        message.body,
                        style: TextStyle(
                          fontSize: 15,
                          color: _isMe ? cs.onPrimary : cs.onSurface,
                          height: 1.4,
                        ),
                      ),

                    // Edited indicator
                    if (message.isEdited)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          'edited',
                          style: TextStyle(
                            fontSize: 10,
                            fontStyle: FontStyle.italic,
                            color: _isMe
                                ? cs.onPrimary.withOpacity(0.6)
                                : cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Timestamp + status
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _formatTime(message.timestamp),
                    style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
                  ),
                  if (_isMe) ...[
                    const SizedBox(width: 3),
                    _statusIcon(cs),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Reply preview ──────────────────────────────────────

  Widget _replyPreview(ColorScheme cs) {
    final preview = message.replyToBody ?? 'Replied to message';
    final sender = message.replyToSender;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border(
          left: BorderSide(
            color: _isMe ? Colors.white.withOpacity(0.6) : cs.primary,
            width: 3,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (sender != null)
            Text(
              sender,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: _isMe ? cs.onPrimary.withOpacity(0.8) : cs.primary,
              ),
            ),
          Text(
            preview,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              color:
                  _isMe ? cs.onPrimary.withOpacity(0.7) : cs.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  // ── Status icon ────────────────────────────────────────

  Widget _statusIcon(ColorScheme cs) {
    switch (message.status) {
      case ChatMessageStatus.sending:
        return Icon(Icons.access_time, size: 12, color: cs.onSurfaceVariant);
      case ChatMessageStatus.sent:
        return Icon(Icons.done_all, size: 12, color: cs.primary);
      case ChatMessageStatus.error:
        return const Icon(Icons.error_outline, size: 12, color: Colors.red);
    }
  }

  // ── Options bottom sheet ───────────────────────────────

  void _showOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.reply),
              title: const Text('Reply'),
              onTap: () {
                Navigator.pop(context);
                onReply();
              },
            ),
            if (message.isText)
              ListTile(
                leading: const Icon(Icons.copy),
                title: const Text('Copy'),
                onTap: () {
                  Navigator.pop(context);
                  Clipboard.setData(ClipboardData(text: message.body));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Copied')),
                  );
                },
              ),
            if (message.canEdit(currentUserId) && onEdit != null)
              ListTile(
                leading: const Icon(Icons.edit),
                title: const Text('Edit'),
                onTap: () {
                  Navigator.pop(context);
                  onEdit!();
                },
              ),
            if (message.canDelete(currentUserId) && onDelete != null)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title:
                    const Text('Delete', style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(context);
                  onDelete!();
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String _senderDisplayName() {
    final id = message.senderId;
    final localPart = id.split(':').first.replaceFirst('@', '');
    final withoutEnv = localPart.contains('-')
        ? localPart.substring(localPart.indexOf('-') + 1)
        : localPart;

    final uuidPattern = RegExp(r'^[0-9a-f\-]{32,}$', caseSensitive: false);
    if (uuidPattern.hasMatch(withoutEnv)) return 'User';

    return withoutEnv
        .replaceAll('.', ' ')
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }

  Color _senderColor(String userId, ColorScheme cs) {
    final colors = [
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.teal,
      Colors.pink,
    ];
    return colors[userId.hashCode.abs() % colors.length];
  }
}

// ─── Audio player widget ──────────────────────────────────

class AudioMessageWidget extends StatefulWidget {
  final ChatMessage message;
  final bool isMe;

  /// Called on first play to download & decrypt the audio.
  /// Returns the local cached file path.
  final Future<String> Function(String messageId) onDownload;

  const AudioMessageWidget({
    super.key,
    required this.message,
    required this.isMe,
    required this.onDownload,
  });

  @override
  State<AudioMessageWidget> createState() => _AudioMessageWidgetState();
}

class _AudioMessageWidgetState extends State<AudioMessageWidget> {
  final _player = AudioPlayer();
  bool _playing = false;
  bool _loading = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;

  /// Cached local path — avoids re-downloading on replay.
  String? _cachedPath;

  @override
  void initState() {
    super.initState();

    if (widget.message.audioDurationMs != null) {
      _duration = Duration(milliseconds: widget.message.audioDurationMs!);
    }

    _player.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          _playing = false;
          _position = Duration.zero;
        });
      }
    });
    _player.onDurationChanged.listen((d) {
      if (mounted) setState(() => _duration = d);
    });
    _player.onPositionChanged.listen((p) {
      if (mounted) setState(() => _position = p);
    });
  }

  Future<void> _toggle() async {
    if (_playing) {
      await _player.pause();
      setState(() => _playing = false);
      return;
    }

    setState(() => _loading = true);
    try {
      if (_cachedPath == null) {
        if (widget.message.audioLocalPath != null) {
          // Just recorded on this device — play directly, no download needed
          _cachedPath = widget.message.audioLocalPath;
        } else {
          // Download & decrypt from Matrix homeserver.
          // Works for both encrypted and plain rooms.
          _cachedPath = await widget.onDownload(widget.message.id);
        }
      }

      await _player.play(DeviceFileSource(_cachedPath!));
      setState(() => _playing = true);
    } catch (e) {
      debugPrint('[AudioMessage] playback error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not play audio: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _seek(double ratio) async {
    final ms = (ratio * _duration.inMilliseconds).round();
    await _player.seek(Duration(milliseconds: ms));
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final iconColor = widget.isMe ? cs.onPrimary : cs.primary;
    final textColor =
        widget.isMe ? cs.onPrimary.withOpacity(0.7) : cs.onSurfaceVariant;
    final trackActive = widget.isMe ? cs.onPrimary : cs.primary;
    final trackInactive = widget.isMe
        ? cs.onPrimary.withOpacity(0.3)
        : cs.onSurface.withOpacity(0.2);

    final progress = _duration.inMilliseconds > 0
        ? (_position.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    return SizedBox(
      width: 200,
      child: Row(children: [
        SizedBox(
          width: 38,
          height: 38,
          child: _loading
              ? Padding(
                  padding: const EdgeInsets.all(8),
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: iconColor,
                  ),
                )
              : IconButton(
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    _playing
                        ? Icons.pause_circle_filled
                        : Icons.play_circle_filled,
                    size: 38,
                    color: iconColor,
                  ),
                  onPressed: _toggle,
                ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  thumbShape:
                      const RoundSliderThumbShape(enabledThumbRadius: 5),
                  trackHeight: 3,
                  overlayShape: SliderComponentShape.noOverlay,
                  activeTrackColor: trackActive,
                  inactiveTrackColor: trackInactive,
                  thumbColor: trackActive,
                ),
                child: Slider(
                  value: progress,
                  onChanged: _seek,
                  min: 0,
                  max: 1,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Row(children: [
                  Icon(Icons.mic, size: 11, color: textColor),
                  const SizedBox(width: 3),
                  Text(
                    _playing || _position > Duration.zero
                        ? _fmt(_position)
                        : _fmt(_duration),
                    style: TextStyle(fontSize: 11, color: textColor),
                  ),
                ]),
              ),
            ],
          ),
        ),
      ]),
    );
  }
}
