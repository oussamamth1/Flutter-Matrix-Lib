import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:matrix/matrix.dart' as matrix;
import 'package:path_provider/path_provider.dart';

/// A single message bubble in the chat timeline.
class MessageBubble extends StatelessWidget {
  final matrix.Event event;
  final bool isMe;
  final matrix.Room room;
  final VoidCallback onReply;
  final VoidCallback? onEdit;

  const MessageBubble({
    super.key,
    required this.event,
    required this.isMe,
    required this.room,
    required this.onReply,
    this.onEdit,
  });

  bool get _isAudio =>
      event.messageType == matrix.MessageTypes.Audio ||
      (event.content['msgtype'] == 'm.audio');

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return GestureDetector(
      onLongPress: () => _showOptions(context),
      child: Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: EdgeInsets.only(
            top: 2,
            bottom: 2,
            left: isMe ? 48 : 0,
            right: isMe ? 0 : 48,
          ),
          child: Column(
            crossAxisAlignment:
                isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              // Sender name (group chats, not me)
              if (!isMe && room.isDirectChat == false)
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 2),
                  child: Text(
                    _senderName(event),
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _senderColor(event.senderId, colorScheme)),
                  ),
                ),

              // Bubble
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: _isAudio ? 10 : 14,
                  vertical: _isAudio ? 8 : 10,
                ),
                decoration: BoxDecoration(
                  color: isMe
                      ? colorScheme.primary
                      : colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: Radius.circular(isMe ? 18 : 4),
                    bottomRight: Radius.circular(isMe ? 4 : 18),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Reply preview
                    if (_isReply) _replyPreview(colorScheme),

                    // Body: audio player or text
                    if (_isAudio)
                      AudioMessageWidget(event: event, isMe: isMe)
                    else
                      Text(
                        event.body,
                        style: TextStyle(
                          fontSize: 15,
                          color: isMe
                              ? colorScheme.onPrimary
                              : colorScheme.onSurface,
                          height: 1.4,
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
                    _formatTime(event.originServerTs),
                    style: TextStyle(
                        fontSize: 10, color: colorScheme.onSurfaceVariant),
                  ),
                  if (isMe) ...[
                    const SizedBox(width: 3),
                    _statusIcon(colorScheme),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool get _isReply {
    final relatesTo = event.content['m.relates_to'];
    return relatesTo is Map && relatesTo['m.in_reply_to'] != null;
  }

  Widget _replyPreview(ColorScheme cs) {
    final body = event.body;
    String preview = 'Replied to message';
    if (body.startsWith('>') && body.contains('\n\n')) {
      preview = body
          .split('\n\n')
          .first
          .replaceAll(RegExp(r'^> <[^>]+> '), '')
          .replaceAll('> ', '')
          .trim();
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border(
          left: BorderSide(
            color: isMe ? Colors.white.withOpacity(0.6) : cs.primary,
            width: 3,
          ),
        ),
      ),
      child: Text(
        preview,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          color: isMe ? cs.onPrimary.withOpacity(0.7) : cs.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _statusIcon(ColorScheme colorScheme) {
    switch (event.status) {
      case matrix.EventStatus.sending:
        return Icon(Icons.access_time,
            size: 12, color: colorScheme.onSurfaceVariant);
      case matrix.EventStatus.sent:
        return Icon(Icons.check, size: 12, color: colorScheme.onSurfaceVariant);
      case matrix.EventStatus.synced:
        return Icon(Icons.done_all, size: 12, color: colorScheme.primary);
      case matrix.EventStatus.error:
        return const Icon(Icons.error_outline, size: 12, color: Colors.red);
      default:
        return Icon(Icons.done_all,
            size: 12, color: colorScheme.onSurfaceVariant);
    }
  }

  void _showOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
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
                  borderRadius: BorderRadius.circular(2)),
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
            // Only show Copy for text messages
            if (!_isAudio)
              ListTile(
                leading: const Icon(Icons.copy),
                title: const Text('Copy'),
                onTap: () {
                  Navigator.pop(context);
                  Clipboard.setData(ClipboardData(text: event.body));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Copied')),
                  );
                },
              ),
            if (onEdit != null && !_isAudio)
              ListTile(
                leading: const Icon(Icons.edit),
                title: const Text('Edit'),
                onTap: () {
                  Navigator.pop(context);
                  onEdit!();
                },
              ),

            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String _senderName(matrix.Event event) {
    // 1. Best source: displayName set by the server (usually the user fullName)
    final displayName = event.senderFromMemoryOrFallback.displayName;
    if (displayName != null &&
        displayName.isNotEmpty &&
        !displayName.startsWith('@')) {
      return displayName;
    }

    // 2. Try room member state directly
    final member = room.unsafeGetUserFromMemoryOrFallback(event.senderId);
    final memberName = member.displayName;
    if (memberName != null &&
        memberName.isNotEmpty &&
        !memberName.startsWith('@')) {
      return memberName;
    }

    // 3. Matrix ID format: @{environment}-{uuid}:{serverName}
    //    e.g. @staging-550e8400-e29b-41d4-a716-446655440000:matrix.example.com
    //    Strip the environment prefix (text before the first '-')
    final localPart = event.senderId.split(':').first.replaceFirst('@', '');
    final withoutEnv = localPart.contains('-')
        ? localPart.substring(localPart.indexOf('-') + 1)
        : localPart;

    // If it looks like a UUID (hex + dashes only), just show "User"
    final uuidPattern = RegExp(r'^[0-9a-f\-]{32,}$', caseSensitive: false);
    if (uuidPattern.hasMatch(withoutEnv)) return 'User';

    // Otherwise humanize: "john.doe" or "john_doe" to "John Doe"
    return withoutEnv
        .replaceAll('.', ' ')
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }

  Color _senderColor(String userId, ColorScheme colorScheme) {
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

// ─────────────────────────────────────────────
// Audio message player widget
// ─────────────────────────────────────────────

class AudioMessageWidget extends StatefulWidget {
  final matrix.Event event;
  final bool isMe;

  const AudioMessageWidget({
    required this.event,
    required this.isMe,
    super.key,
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

  // Cache the temp file path so we don't re-download on every play
  String? _cachedPath;

  @override
  void initState() {
    super.initState();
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
        // Download & decrypt from Matrix
        final matrixFile = await widget.event.downloadAndDecryptAttachment();
        final tempDir = await getTemporaryDirectory();
        final tempFile = File(
            '${tempDir.path}/voice_${widget.event.eventId.replaceAll(':', '_')}.m4a');
        await tempFile.writeAsBytes(matrixFile.bytes);
        _cachedPath = tempFile.path;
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
    final trackActiveColor = widget.isMe ? cs.onPrimary : cs.primary;
    final trackInactiveColor = widget.isMe
        ? cs.onPrimary.withOpacity(0.3)
        : cs.onSurface.withOpacity(0.2);

    final progress = _duration.inMilliseconds > 0
        ? (_position.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    return SizedBox(
      width: 200,
      child: Row(
        children: [
          // Play / Pause button
          SizedBox(
            width: 38,
            height: 38,
            child: _loading
                ? Padding(
                    padding: const EdgeInsets.all(8),
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: iconColor),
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
                // Progress slider
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    thumbShape:
                        const RoundSliderThumbShape(enabledThumbRadius: 5),
                    trackHeight: 3,
                    overlayShape: SliderComponentShape.noOverlay,
                    activeTrackColor: trackActiveColor,
                    inactiveTrackColor: trackInactiveColor,
                    thumbColor: trackActiveColor,
                  ),
                  child: Slider(
                    value: progress,
                    onChanged: _seek,
                    min: 0,
                    max: 1,
                  ),
                ),
                // Time + mic icon
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Row(
                    children: [
                      Icon(Icons.mic, size: 11, color: textColor),
                      const SizedBox(width: 3),
                      Text(
                        _playing || _position > Duration.zero
                            ? _fmt(_position)
                            : _fmt(_duration),
                        style: TextStyle(fontSize: 11, color: textColor),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
