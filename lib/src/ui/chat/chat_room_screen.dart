// // import 'dart:io';
// // import 'package:flutter/material.dart';
// // import 'package:flutter/services.dart';
// // import 'package:flutter_riverpod/flutter_riverpod.dart';
// // import 'package:matrix/matrix.dart' as matrix;
// // import 'package:zt_lib_chat/src/audio/audio_recorder_service.dart';
// // import 'package:zt_lib_chat/src/matrix/contact_avatar_cache.dart';
// // import 'package:zt_lib_chat/src/providers/matrix_client_provider.dart';
// // import 'package:zt_lib_chat/src/providers/chat_session_provider.dart';
// // import 'package:zt_lib_chat/src/providers/chat_config_provider.dart';
// // import 'package:zt_lib_chat/src/ui/chat/message_bubble.dart';
// // import 'package:zt_lib_chat/src/ui/rooms/room_avatar.dart';
// // import 'package:zt_lib_chat/src/ui/rooms/timestamp_formatter.dart';

// // class ChatRoomScreen extends ConsumerStatefulWidget {
// //   final String roomId;
// //   final String? roomName;
// //   final String? roomAvatar;
// //   final void Function(String roomId)? onNewRoom;

// //   const ChatRoomScreen({
// //     super.key,
// //     required this.roomId,
// //     this.roomName,
// //     this.roomAvatar,
// //     this.onNewRoom,
// //   });

// //   @override
// //   ConsumerState<ChatRoomScreen> createState() => _ChatRoomScreenState();
// // }

// // class _ChatRoomScreenState extends ConsumerState<ChatRoomScreen> {
// //   final _controller = TextEditingController();
// //   final _scrollCtrl = ScrollController();
// //   final _focusNode = FocusNode();
// //   final _audioRecorder = AudioRecorderService();

// //   // Recording state
// //   bool _isRecording = false;
// //   bool _hasRecording = false;
// //   String? _recordedPath;
// //   int _recordingSeconds = 0;
// //   dynamic _recordingTimer; // Timer

// //   bool _sending = false;
// //   bool _loadingHistory = false;
// //   bool _canLoadMore = true;
// //   bool _showScrollToBottom = false;
// //   String? _editingEventId;
// //   String? _replyToEventId;
// //   String? _replyToBody;
// //   matrix.Timeline? _timeline;
// //   matrix.Room? _room;

// //   @override
// //   void initState() {
// //     super.initState();
// //     _scrollCtrl.addListener(_onScroll);
// //     WidgetsBinding.instance.addPostFrameCallback(
// //         (_) => _loadTimeline().then((_) => _scrollToBottom()));
// //   }

// //   void _onScroll() {
// //     if (_timeline == null) return;
// //     final pos = _scrollCtrl.position;
// //     if (pos.maxScrollExtent <= 0) return;

// //     // Show button when NOT near bottom, hide when near bottom
// //     final isNearBottom = pos.pixels >= pos.maxScrollExtent - 100;
// //     if (_showScrollToBottom == isNearBottom) {
// //       setState(() => _showScrollToBottom = !isNearBottom);
// //     }

// //     // Load older messages when near top
// //     if (!_canLoadMore || _loadingHistory) return;
// //     final threshold = ref.read(chatConfigProvider).loadMoreThreshold;
// //     if (pos.pixels <= threshold) _loadMoreHistory();
// //   }

// //   Future<void> _loadMoreHistory() async {
// //     if (_loadingHistory || _timeline == null || !_canLoadMore) return;
// //     // Mark as loading but do NOT setState yet — avoids flicker
// //     _loadingHistory = true;

// //     try {
// //       final msgsBefore = _messages.length;

// //       // Capture scroll anchor BEFORE new items are inserted

// //       await _timeline?.getRoomEvents(
// //         direction: matrix.Direction.b,
// //         historyCount: ref.read(chatConfigProvider).historyRoomCount,
// //         filter: matrix.StateFilter(types: [matrix.EventTypes.Message]),
// //       );
// //       await _timeline!.requestHistory(
// //         historyCount: ref.read(chatConfigProvider).historyCount,
// //         filter: matrix.StateFilter(
// //             types: [matrix.EventTypes.Message], lazyLoadMembers: true),
// //       );
// //       final anchorOffset =
// //           _scrollCtrl.hasClients ? _scrollCtrl.position.pixels : 0.0;

// //       if (!mounted) return;

// //       final msgsAfter = _messages.length;
// //       final newCount = msgsAfter - msgsBefore;
// //       debugPrint(
// //           '[Chat] history: +$newCount events ($msgsBefore → $msgsAfter)');

// //       if (newCount == 0) {
// //         _canLoadMore = false;
// //         debugPrint('[Chat] Reached beginning of history');
// //         if (mounted) setState(() {});
// //         return;
// //       }

// //       // Restore scroll position silently so user doesn't see a jump
// //       WidgetsBinding.instance.addPostFrameCallback((_) {
// //         if (!mounted || !_scrollCtrl.hasClients) return;
// //         final newMax = _scrollCtrl.position.maxScrollExtent;
// //         final oldMax = newMax - (anchorOffset);
// //         // Jump instantly (no animation) to keep perceived position stable
// //         _scrollCtrl.jumpTo(
// //           (anchorOffset + (newMax - oldMax)).clamp(0.0, newMax),
// //         );
// //       });

// //       // Single setState after everything is settled
// //       if (mounted) setState(() {});
// //     } catch (e) {
// //       debugPrint('[Chat] loadMoreHistory error: \$e');
// //       if (mounted) setState(() {});
// //     } finally {
// //       _loadingHistory = false;
// //     }
// //   }

// //   @override
// //   void dispose() {
// //     _scrollCtrl.removeListener(_onScroll);
// //     _controller.dispose();
// //     _scrollCtrl.dispose();
// //     _focusNode.dispose();
// //     _timeline?.cancelSubscriptions();
// //     _audioRecorder.dispose();
// //     super.dispose();
// //   }

// //   Future<void> _loadTimeline() async {
// //     final client = ref.read(rawMatrixClientProvider);
// //     if (client == null) return;

// //     _room = client.getRoomById(widget.roomId);
// //     if (_room == null) return;

// //     // Seed ChatConfig from ZtChatConfig once on init
// //     try {
// //       final ztConfig = ref.read(ztChatConfigProvider);
// //       ref.read(chatConfigProvider.notifier).update(ChatConfig(
// //             historyCount: ztConfig.historyCount,
// //             loadMoreThreshold: ztConfig.loadMoreThreshold,
// //             historyRoomCount: ztConfig.historyRoomCount,
// //           ));
// //     } catch (_) {
// //       // ztChatConfigProvider not overridden — defaults used
// //     }

// //     final timeline = await _room!.getTimeline(
// //       onUpdate: () {
// //         if (!mounted) return;
// //         // Only rebuild for new incoming messages, not history loads
// //         if (!_loadingHistory) setState(() {});
// //       },
// //     );

// //     if (!mounted) return;

// //     // Set timeline immediately so spinner shows the list ASAP
// //     _timeline = timeline;
// //     _canLoadMore = true;
// //     setState(() {});

// //     // Load members in background — no blocking await
// //     _room!.requestParticipants().then((_) {
// //       if (mounted) setState(() {});
// //     }).catchError((e) {
// //       debugPrint('[Chat] requestParticipants error: \$e');
// //     });

// //     // Initial history fetch — this is the ONLY call on startup
// //     await _loadMoreHistory();

// //     // Scroll to bottom after first paint
// //     _scrollToBottom();
// //   }

// //   void _scrollToBottom() {
// //     WidgetsBinding.instance.addPostFrameCallback((_) {
// //       if (_scrollCtrl.hasClients) {
// //         _scrollCtrl.animateTo(
// //           _scrollCtrl.position.maxScrollExtent,
// //           duration: const Duration(milliseconds: 250),
// //           curve: Curves.easeOut,
// //         );
// //       }
// //     });
// //   }

// //   // ─── Recording ───────────────────────────────────────────

// //   Future<void> _startRecording() async {
// //     HapticFeedback.mediumImpact();
// //     await _audioRecorder.start();
// //     if (!mounted) return;
// //     setState(() {
// //       _isRecording = true;
// //       _hasRecording = false;
// //       _recordedPath = null;
// //       _recordingSeconds = 0;
// //     });
// //     // Tick timer every second
// //     _recordingTimer = Stream.periodic(const Duration(seconds: 1)).listen((_) {
// //       if (mounted && _isRecording) {
// //         setState(() => _recordingSeconds++);
// //       }
// //     });
// //   }

// //   Future<void> _stopRecording() async {
// //     _recordingTimer?.cancel();
// //     final path = await _audioRecorder.stop();
// //     if (!mounted) return;
// //     setState(() {
// //       _isRecording = false;
// //       _hasRecording = path != null;
// //       _recordedPath = path;
// //     });
// //     HapticFeedback.lightImpact();
// //   }

// //   Future<void> _cancelRecording() async {
// //     _recordingTimer?.cancel();
// //     await _audioRecorder.cancel();
// //     if (!mounted) return;
// //     setState(() {
// //       _isRecording = false;
// //       _hasRecording = false;
// //       _recordedPath = null;
// //       _recordingSeconds = 0;
// //     });
// //   }

// //   Future<void> _discardRecording() async {
// //     if (_recordedPath != null) {
// //       try {
// //         await File(_recordedPath!).delete();
// //       } catch (_) {}
// //     }
// //     setState(() {
// //       _hasRecording = false;
// //       _recordedPath = null;
// //       _recordingSeconds = 0;
// //     });
// //   }

// //   String _formatDuration(int seconds) {
// //     final m = (seconds ~/ 60).toString().padLeft(2, '0');
// //     final s = (seconds % 60).toString().padLeft(2, '0');
// //     return '$m:$s';
// //   }

// //   // ─── Send ─────────────────────────────────────────────────

// //   Future<void> _send() async {
// //     final text = _controller.text.trim();
// //     if (text.isEmpty || _room == null || _sending) return;
// //     setState(() => _sending = true);
// //     _controller.clear();
// //     try {
// //       if (_editingEventId != null) {
// //         await _room!.sendTextEvent(text, editEventId: _editingEventId);
// //         setState(() => _editingEventId = null);
// //       } else if (_replyToEventId != null) {
// //         final replyEvent = _timeline?.events.firstWhere(
// //           (e) => e.eventId == _replyToEventId,
// //           orElse: () => _timeline!.events.first,
// //         );
// //         await _room!.sendTextEvent(text, inReplyTo: replyEvent);
// //         setState(() {
// //           _replyToEventId = null;
// //           _replyToBody = null;
// //         });
// //       } else {
// //         await _room!.sendTextEvent(text);
// //       }
// //       _scrollToBottom();
// //     } catch (e) {
// //       if (mounted) {
// //         _controller.text = text;
// //         ScaffoldMessenger.of(context).showSnackBar(
// //           SnackBar(content: Text('Failed to send: $e')),
// //         );
// //       }
// //     } finally {
// //       if (mounted) setState(() => _sending = false);
// //     }
// //   }

// //   Future<void> _sendAudio(String filePath) async {
// //     if (_room == null || _sending) return;
// //     setState(() => _sending = true);
// //     try {
// //       final file = File(filePath);
// //       final bytes = await file.readAsBytes();
// //       final matrixFile = matrix.MatrixAudioFile(
// //         bytes: bytes,
// //         name: 'voice_message.m4a',
// //         mimeType: 'audio/m4a',
// //       );
// //       if (_replyToEventId != null) {
// //         final replyEvent = _timeline?.events.firstWhere(
// //           (e) => e.eventId == _replyToEventId,
// //           orElse: () => _timeline!.events.first,
// //         );
// //         await _room!.sendFileEvent(matrixFile, inReplyTo: replyEvent);
// //         setState(() {
// //           _replyToEventId = null;
// //           _replyToBody = null;
// //         });
// //       } else {
// //         await _room!.sendFileEvent(matrixFile);
// //       }
// //       setState(() {
// //         _hasRecording = false;
// //         _recordedPath = null;
// //         _recordingSeconds = 0;
// //       });
// //       _scrollToBottom();
// //     } catch (e) {
// //       if (mounted) {
// //         ScaffoldMessenger.of(context).showSnackBar(
// //           SnackBar(content: Text('Failed to send audio: $e')),
// //         );
// //       }
// //     } finally {
// //       if (mounted) setState(() => _sending = false);
// //     }
// //   }

// //   void _startReply(matrix.Event event) {
// //     setState(() {
// //       _replyToEventId = event.eventId;
// //       _replyToBody = event.body;
// //       _editingEventId = null;
// //     });
// //     WidgetsBinding.instance.addPostFrameCallback((_) {
// //       if (mounted) _focusNode.requestFocus();
// //     });
// //   }

// //   void _startEdit(matrix.Event event) {
// //     setState(() {
// //       _editingEventId = event.eventId;
// //       _replyToEventId = null;
// //       _replyToBody = null;
// //     });
// //     _controller.text = event.body;
// //     WidgetsBinding.instance.addPostFrameCallback((_) {
// //       if (mounted) _focusNode.requestFocus();
// //     });
// //   }

// //   void _cancelCompose() {
// //     setState(() {
// //       _editingEventId = null;
// //       _replyToEventId = null;
// //       _replyToBody = null;
// //     });
// //     _controller.clear();
// //   }

// //   List<matrix.Event> get _messages {
// //     if (_timeline == null) return [];
// //     // .reversed → oldest-first; ListView is NOT reversed, scrolls top=old bottom=new
// //     return _timeline!.events.reversed
// //         .where((e) =>
// //             e.type == matrix.EventTypes.Message &&
// //             e.status != matrix.EventStatus.error)
// //         .toList();
// //   }

// //   @override
// //   Widget build(BuildContext context) {
// //     final cs = Theme.of(context).colorScheme;
// //     final myId = ref.read(rawMatrixClientProvider)?.userID ?? '';
// //     final msgs = _messages;

// //     return Scaffold(
// //       backgroundColor: cs.surface,
// //       appBar: _appBar(context, cs),
// //       body: Column(children: [
// //         Expanded(
// //           child: _timeline == null
// //               ? const Center(child: CircularProgressIndicator.adaptive())
// //               : msgs.isEmpty
// //                   ? _empty(cs)
// //                   : Stack(children: [
// //                       ListView.builder(
// //                         controller: _scrollCtrl,
// //                         padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
// //                         itemCount: msgs.length + (!_canLoadMore ? 1 : 0),
// //                         itemBuilder: (_, i) {
// //                           // First item = "Beginning of conversation" when history exhausted
// //                           if (!_canLoadMore && i == 0) {
// //                             return Padding(
// //                               padding: const EdgeInsets.symmetric(vertical: 16),
// //                               child: Row(children: [
// //                                 Expanded(
// //                                     child: Divider(color: cs.outlineVariant)),
// //                                 Padding(
// //                                   padding: const EdgeInsets.symmetric(
// //                                       horizontal: 12),
// //                                   child: Text(
// //                                     'Beginning of conversation',
// //                                     style: TextStyle(
// //                                         fontSize: 11,
// //                                         color: cs.onSurfaceVariant),
// //                                   ),
// //                                 ),
// //                                 Expanded(
// //                                     child: Divider(color: cs.outlineVariant)),
// //                               ]),
// //                             );
// //                           }
// //                           final msgIndex = !_canLoadMore ? i - 1 : i;
// //                           final event = msgs[msgIndex];
// //                           final isMe = event.senderId == myId;
// //                           final showDate = msgIndex == 0 ||
// //                               !_sameDay(msgs[msgIndex - 1].originServerTs,
// //                                   event.originServerTs);
// //                           return Column(children: [
// //                             if (showDate)
// //                               _dateDivider(event.originServerTs, cs),
// //                             MessageBubble(
// //                               event: event,
// //                               isMe: isMe,
// //                               room: _room!,
// //                               onReply: () => _startReply(event),
// //                               onEdit: isMe ? () => _startEdit(event) : null,
// //                             ),
// //                           ]);
// //                         },
// //                       ),
// //                       // Scroll to bottom button
// //                     ]),
// //         ),
// //         if (_editingEventId != null || _replyToEventId != null) _contextBar(cs),
// //         _inputBar(cs),
// //       ]),
// //     );
// //   }

// //   String _resolvedTitle() {
// //     final room = _room;
// //     final fallback = widget.roomName ?? 'Chat';

// //     if (room == null) return fallback;

// //     if (room.isDirectChat) {
// //       final otherId = room.directChatMatrixID;
// //       if (otherId != null) {
// //         final cachedName = ContactAvatarCache.instance.getName(otherId);
// //         if (cachedName != null && cachedName.trim().isNotEmpty) {
// //           return cachedName;
// //         }
// //       }
// //     }

// //     final name = room.getLocalizedDisplayname();
// //     if (name.isNotEmpty) return name;

// //     return fallback;
// //   }

// //   String? _resolvedAvatarUrl() {
// //     final room = _room;
// //     if (room == null) return widget.roomAvatar;

// //     if (room.avatar != null) {
// //       return room.avatar.toString();
// //     }

// //     if (room.isDirectChat) {
// //       final otherId = room.directChatMatrixID;
// //       if (otherId != null) {
// //         final cached = ContactAvatarCache.instance.get(otherId);
// //         if (cached != null && cached.isNotEmpty) {
// //           return cached;
// //         }
// //       }
// //     }

// //     return widget.roomAvatar;
// //   }

// //   PreferredSizeWidget _appBar(BuildContext context, ColorScheme cs) => AppBar(
// //         backgroundColor: cs.surface,
// //         automaticallyImplyLeading: false,
// //         surfaceTintColor: Colors.transparent,
// //         elevation: 0,
// //         titleSpacing: 0,
// //         title: Padding(
// //           padding: const EdgeInsets.all(8.0),
// //           child: Row(children: [
// //             RoomAvatar(
// //               isDirect: _room?.isDirectChat ?? false,
// //               displayName: _resolvedTitle(),
// //               avatarUrl: _resolvedAvatarUrl(),
// //             ),
// //             const SizedBox(width: 10),
// //             Expanded(
// //               child: Column(
// //                   crossAxisAlignment: CrossAxisAlignment.start,
// //                   children: [
// //                     Text(
// //                       _resolvedTitle(),
// //                       style: const TextStyle(
// //                         fontSize: 16,
// //                         fontWeight: FontWeight.w600,
// //                       ),
// //                       overflow: TextOverflow.ellipsis,
// //                     ),
// //                     Text(
// //                       _room?.isDirectChat == true
// //                           ? 'Direct message'
// //                           : '${_room?.membership ?? 0} members',
// //                       style:
// //                           TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
// //                     ),
// //                   ]),
// //             ),
// //           ]),
// //         ),
// //       );

// //   Widget _empty(ColorScheme cs) => Center(
// //         child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
// //           Icon(Icons.chat_bubble_outline, size: 56, color: cs.outlineVariant),
// //           const SizedBox(height: 12),
// //           Text('No messages yet', style: TextStyle(color: cs.onSurfaceVariant)),
// //           const SizedBox(height: 4),
// //           Text('Say hello!',
// //               style: TextStyle(fontSize: 12, color: cs.outlineVariant)),
// //         ]),
// //       );

// //   Widget _dateDivider(DateTime dt, ColorScheme cs) => Padding(
// //         padding: const EdgeInsets.symmetric(vertical: 12),
// //         child: Row(children: [
// //           Expanded(child: Divider(color: cs.outlineVariant)),
// //           Padding(
// //             padding: const EdgeInsets.symmetric(horizontal: 12),
// //             child: Text(TimestampFormatter.formatDate(dt),
// //                 style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
// //           ),
// //           Expanded(child: Divider(color: cs.outlineVariant)),
// //         ]),
// //       );

// //   Widget _contextBar(ColorScheme cs) => Container(
// //         color: cs.surfaceContainerHighest,
// //         padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
// //         child: Row(children: [
// //           Icon(_editingEventId != null ? Icons.edit : Icons.reply,
// //               size: 16, color: cs.primary),
// //           const SizedBox(width: 8),
// //           Expanded(
// //             child: Text(
// //               _editingEventId != null
// //                   ? 'Editing message'
// //                   : 'Replying to: ${_replyToBody ?? ''}',
// //               style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
// //               overflow: TextOverflow.ellipsis,
// //             ),
// //           ),
// //           IconButton(
// //             icon: const Icon(Icons.close, size: 18),
// //             onPressed: _cancelCompose,
// //             padding: EdgeInsets.zero,
// //             constraints: const BoxConstraints(),
// //           ),
// //         ]),
// //       );

// //   // ─── Input bar ────────────────────────────────────────────

// //   Widget _inputBar(ColorScheme cs) {
// //     // Show recording-in-progress bar
// //     if (_isRecording) return _recordingBar(cs);

// //     // Show recorded preview bar (send or delete)
// //     if (_hasRecording) return _recordedPreviewBar(cs);

// //     // Normal input
// //     return SafeArea(
// //       child: Container(
// //         decoration: BoxDecoration(
// //           color: cs.surface,
// //           boxShadow: [
// //             BoxShadow(
// //               color: Colors.black.withOpacity(0.06),
// //               blurRadius: 8,
// //               offset: const Offset(0, -2),
// //             )
// //           ],
// //         ),
// //         padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
// //         child: Row(children: [
// //           Expanded(
// //             child: TextField(
// //               controller: _controller,
// //               focusNode: _focusNode,
// //               minLines: 1,
// //               maxLines: 5,
// //               textCapitalization: TextCapitalization.sentences,
// //               decoration: InputDecoration(
// //                 hintText: 'Message…',
// //                 filled: true,
// //                 fillColor: cs.surfaceContainerHighest,
// //                 border: OutlineInputBorder(
// //                   borderRadius: BorderRadius.circular(24),
// //                   borderSide: BorderSide.none,
// //                 ),
// //                 contentPadding:
// //                     const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
// //               ),
// //               onSubmitted: (_) => _send(),
// //             ),
// //           ),
// //           const SizedBox(width: 8),
// //           _sending
// //               ? const SizedBox(
// //                   width: 44,
// //                   height: 44,
// //                   child: Center(
// //                     child: SizedBox(
// //                       width: 22,
// //                       height: 22,
// //                       child: CircularProgressIndicator(strokeWidth: 2),
// //                     ),
// //                   ),
// //                 )
// //               : ValueListenableBuilder<TextEditingValue>(
// //                   valueListenable: _controller,
// //                   builder: (_, value, __) {
// //                     if (value.text.trim().isNotEmpty) {
// //                       return Material(
// //                         color: cs.primary,
// //                         borderRadius: BorderRadius.circular(22),
// //                         child: InkWell(
// //                           borderRadius: BorderRadius.circular(22),
// //                           onTap: _send,
// //                           child: const SizedBox(
// //                             width: 44,
// //                             height: 44,
// //                             child: Icon(Icons.send_rounded,
// //                                 color: Colors.white, size: 20),
// //                           ),
// //                         ),
// //                       );
// //                     }
// //                     // Mic button — tap to start, tap again to stop
// //                     return GestureDetector(
// //                       onTap: _startRecording,
// //                       child: Material(
// //                         color: cs.primary,
// //                         borderRadius: BorderRadius.circular(22),
// //                         child: const SizedBox(
// //                           width: 44,
// //                           height: 44,
// //                           child: Icon(Icons.mic, color: Colors.white, size: 22),
// //                         ),
// //                       ),
// //                     );
// //                   },
// //                 ),
// //         ]),
// //       ),
// //     );
// //   }

// //   /// Bar shown while actively recording
// //   Widget _recordingBar(ColorScheme cs) => SafeArea(
// //         child: Container(
// //           decoration: BoxDecoration(
// //             color: cs.surface,
// //             boxShadow: [
// //               BoxShadow(
// //                 color: Colors.black.withOpacity(0.06),
// //                 blurRadius: 8,
// //                 offset: const Offset(0, -2),
// //               )
// //             ],
// //           ),
// //           padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
// //           child: Row(children: [
// //             // Cancel
// //             GestureDetector(
// //               onTap: _cancelRecording,
// //               child: Container(
// //                 width: 40,
// //                 height: 40,
// //                 decoration: BoxDecoration(
// //                   color: cs.errorContainer,
// //                   shape: BoxShape.circle,
// //                 ),
// //                 child: Icon(Icons.delete_outline,
// //                     color: cs.onErrorContainer, size: 20),
// //               ),
// //             ),
// //             const SizedBox(width: 12),
// //             // Waveform placeholder + timer
// //             Expanded(
// //               child: Row(children: [
// //                 _PulsingDot(color: cs.error),
// //                 const SizedBox(width: 8),
// //                 Text(
// //                   _formatDuration(_recordingSeconds),
// //                   style: TextStyle(
// //                       fontSize: 16,
// //                       fontWeight: FontWeight.w600,
// //                       color: cs.error),
// //                 ),
// //                 const SizedBox(width: 8),
// //                 Expanded(
// //                   child: _WaveformPlaceholder(color: cs.error),
// //                 ),
// //               ]),
// //             ),
// //             const SizedBox(width: 12),
// //             // Stop (produces preview)
// //             GestureDetector(
// //               onTap: _stopRecording,
// //               child: Container(
// //                 width: 48,
// //                 height: 48,
// //                 decoration: BoxDecoration(
// //                   color: cs.error,
// //                   shape: BoxShape.circle,
// //                 ),
// //                 child: const Icon(Icons.stop_rounded,
// //                     color: Colors.white, size: 24),
// //               ),
// //             ),
// //           ]),
// //         ),
// //       );

// //   /// Bar shown after recording is done — send or discard
// //   Widget _recordedPreviewBar(ColorScheme cs) => SafeArea(
// //         child: Container(
// //           decoration: BoxDecoration(
// //             color: cs.surface,
// //             boxShadow: [
// //               BoxShadow(
// //                 color: Colors.black.withOpacity(0.06),
// //                 blurRadius: 8,
// //                 offset: const Offset(0, -2),
// //               )
// //             ],
// //           ),
// //           padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
// //           child: Row(children: [
// //             // Delete recording
// //             GestureDetector(
// //               onTap: _discardRecording,
// //               child: Container(
// //                 width: 40,
// //                 height: 40,
// //                 decoration: BoxDecoration(
// //                   color: cs.errorContainer,
// //                   shape: BoxShape.circle,
// //                 ),
// //                 child: Icon(Icons.delete_outline,
// //                     color: cs.onErrorContainer, size: 20),
// //               ),
// //             ),
// //             const SizedBox(width: 12),
// //             // Preview info
// //             Expanded(
// //               child: Row(children: [
// //                 Icon(Icons.mic, color: cs.primary, size: 20),
// //                 const SizedBox(width: 8),
// //                 Text(
// //                   'Voice message · ${_formatDuration(_recordingSeconds)}',
// //                   style: TextStyle(
// //                       fontSize: 14,
// //                       fontWeight: FontWeight.w500,
// //                       color: cs.onSurface),
// //                 ),
// //               ]),
// //             ),
// //             const SizedBox(width: 12),
// //             // Send
// //             _sending
// //                 ? const SizedBox(
// //                     width: 48,
// //                     height: 48,
// //                     child: Center(
// //                       child: SizedBox(
// //                           width: 24,
// //                           height: 24,
// //                           child: CircularProgressIndicator(strokeWidth: 2)),
// //                     ),
// //                   )
// //                 : GestureDetector(
// //                     onTap: () {
// //                       if (_recordedPath != null) _sendAudio(_recordedPath!);
// //                     },
// //                     child: Container(
// //                       width: 48,
// //                       height: 48,
// //                       decoration: BoxDecoration(
// //                         color: cs.primary,
// //                         shape: BoxShape.circle,
// //                       ),
// //                       child: const Icon(Icons.send_rounded,
// //                           color: Colors.white, size: 22),
// //                     ),
// //                   ),
// //           ]),
// //         ),
// //       );

// //   bool _sameDay(DateTime a, DateTime b) =>
// //       a.year == b.year && a.month == b.month && a.day == b.day;
// // }

// // // ─── Helper widgets ───────────────────────────────────────

// // class _PulsingDot extends StatefulWidget {
// //   final Color color;
// //   const _PulsingDot({required this.color});

// //   @override
// //   State<_PulsingDot> createState() => _PulsingDotState();
// // }

// // class _PulsingDotState extends State<_PulsingDot>
// //     with SingleTickerProviderStateMixin {
// //   late final AnimationController _ctrl;

// //   @override
// //   void initState() {
// //     super.initState();
// //     _ctrl = AnimationController(
// //       vsync: this,
// //       duration: const Duration(milliseconds: 800),
// //     )..repeat(reverse: true);
// //   }

// //   @override
// //   void dispose() {
// //     _ctrl.dispose();
// //     super.dispose();
// //   }

// //   @override
// //   Widget build(BuildContext context) => FadeTransition(
// //         opacity: _ctrl,
// //         child: Container(
// //           width: 10,
// //           height: 10,
// //           decoration:
// //               BoxDecoration(color: widget.color, shape: BoxShape.circle),
// //         ),
// //       );
// // }

// // class _WaveformPlaceholder extends StatefulWidget {
// //   final Color color;
// //   const _WaveformPlaceholder({required this.color});

// //   @override
// //   State<_WaveformPlaceholder> createState() => _WaveformPlaceholderState();
// // }

// // class _WaveformPlaceholderState extends State<_WaveformPlaceholder>
// //     with SingleTickerProviderStateMixin {
// //   late final AnimationController _ctrl;

// //   @override
// //   void initState() {
// //     super.initState();
// //     _ctrl = AnimationController(
// //       vsync: this,
// //       duration: const Duration(milliseconds: 600),
// //     )..repeat(reverse: true);
// //   }

// //   @override
// //   void dispose() {
// //     _ctrl.dispose();
// //     super.dispose();
// //   }

// //   @override
// //   Widget build(BuildContext context) => AnimatedBuilder(
// //         animation: _ctrl,
// //         builder: (_, __) => Row(
// //           mainAxisAlignment: MainAxisAlignment.spaceEvenly,
// //           crossAxisAlignment: CrossAxisAlignment.center,
// //           children: List.generate(12, (i) {
// //             final phase = (i / 12 + _ctrl.value) % 1.0;
// //             final h = 4.0 + 16.0 * (0.5 - (phase - 0.5).abs()) * 2;
// //             return Container(
// //               width: 3,
// //               height: h.clamp(4.0, 20.0),
// //               decoration: BoxDecoration(
// //                 color: widget.color.withOpacity(0.7),
// //                 borderRadius: BorderRadius.circular(2),
// //               ),
// //             );
// //           }),
// //         ),
// //       );
// // }
// import 'dart:io';
// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:matrix/matrix.dart' as matrix;
// import 'package:zt_lib_chat/src/audio/audio_recorder_service.dart';
// import 'package:zt_lib_chat/src/providers/matrix_client_provider.dart';
// import 'package:zt_lib_chat/src/providers/chat_session_provider.dart';
// import 'package:zt_lib_chat/src/providers/chat_config_provider.dart';
// import 'package:zt_lib_chat/src/ui/chat/message_bubble.dart';
// import 'package:zt_lib_chat/src/ui/rooms/room_avatar.dart';
// import 'package:zt_lib_chat/src/ui/rooms/timestamp_formatter.dart';

// class ChatRoomScreen extends ConsumerStatefulWidget {
//   final String roomId;
//   final String? roomName;
//   final String? roomAvatar;
//   final void Function(String roomId)? onNewRoom;

//   const ChatRoomScreen({
//     super.key,
//     required this.roomId,
//     this.roomName,
//     this.roomAvatar,
//     this.onNewRoom,
//   });

//   @override
//   ConsumerState<ChatRoomScreen> createState() => _ChatRoomScreenState();
// }

// class _ChatRoomScreenState extends ConsumerState<ChatRoomScreen> {
//   final _controller = TextEditingController();
//   final _scrollCtrl = ScrollController();
//   final _focusNode = FocusNode();
//   final _audioRecorder = AudioRecorderService();

//   // Recording state
//   bool _isRecording = false;
//   bool _hasRecording = false;
//   String? _recordedPath;
//   int _recordingSeconds = 0;
//   dynamic _recordingTimer; // Timer

//   bool _sending = false;
//   bool _loadingHistory = false;
//   bool _canLoadMore = true;
//   bool _showScrollToBottom = false;

//   int? _firstUnreadIndex; // null = all read → scroll to bottom
//   String? _editingEventId;
//   String? _replyToEventId;
//   String? _replyToBody;
//   matrix.Timeline? _timeline;
//   matrix.Room? _room;

//   @override
//   void initState() {
//     super.initState();
//     _scrollCtrl.addListener(_onScroll);
//     WidgetsBinding.instance.addPostFrameCallback((_) async {
//       await _loadTimeline();
//       _findFirstUnread();
//       _scrollToFirstUnreadOrBottom();
//       _markRoomAsRead();
//     });
//   }

//   void _onScroll() {
//     if (_timeline == null) return;
//     final pos = _scrollCtrl.position;
//     if (pos.maxScrollExtent <= 0) return;

//     // Show button when NOT near bottom, hide when near bottom
//     final isNearBottom = pos.pixels >= pos.maxScrollExtent - 100;
//     if (_showScrollToBottom == isNearBottom) {
//       setState(() => _showScrollToBottom = !isNearBottom);
//     }

//     // Load older messages when near top
//     if (!_canLoadMore || _loadingHistory) return;
//     final threshold = ref.read(chatConfigProvider).loadMoreThreshold;
//     if (pos.pixels <= threshold) _loadMoreHistory();
//   }

//   Future<void> _markRoomAsRead() async {
//     try {
//       final room = _timeline?.room;
//       if (room == null) return;

//       final lastEvent = room.lastEvent;
//       if (lastEvent == null) return;

//       await room.setReadMarker(
//         lastEvent.eventId,
//         mRead: lastEvent.eventId,
//       );

//       debugPrint('[Chat] marked as read: ${room.id}');
//     } catch (e) {
//       debugPrint('[Chat] markAsRead error (non-fatal): $e');
//     }
//   }

//   Future<void> _loadMoreHistory() async {
//     if (_loadingHistory || _timeline == null || !_canLoadMore) return;
//     // Mark as loading but do NOT setState yet — avoids flicker
//     _loadingHistory = true;

//     try {
//       final msgsBefore = _messages.length;

//       // Capture scroll anchor BEFORE new items are inserted
//       final anchorOffset =
//           _scrollCtrl.hasClients ? _scrollCtrl.position.pixels : 0.0;
//       await _timeline?.getRoomEvents(
//         direction: matrix.Direction.b,
//         historyCount: ref.read(chatConfigProvider).historyRoomCount,
//         filter: matrix.StateFilter(types: [matrix.EventTypes.Message]),
//       );
//       await _timeline!.requestHistory(
//         historyCount: ref.read(chatConfigProvider).historyCount,
//       );

//       if (!mounted) return;

//       final msgsAfter = _messages.length;
//       final newCount = msgsAfter - msgsBefore;
//       debugPrint(
//           '[Chat] history: +$newCount events ($msgsBefore → $msgsAfter)');

//       if (newCount == 0) {
//         _canLoadMore = false;
//         debugPrint('[Chat] Reached beginning of history');
//         if (mounted) setState(() {});
//         return;
//       }

//       // Restore scroll position silently so user doesn't see a jump
//       WidgetsBinding.instance.addPostFrameCallback((_) {
//         if (!mounted || !_scrollCtrl.hasClients) return;
//         final newMax = _scrollCtrl.position.maxScrollExtent;
//         final oldMax = newMax - (anchorOffset);
//         // Jump instantly (no animation) to keep perceived position stable
//         _scrollCtrl.jumpTo(
//           (anchorOffset + (newMax - oldMax)).clamp(0.0, newMax),
//         );
//       });

//       // Single setState after everything is settled
//       if (mounted) setState(() {});
//     } catch (e) {
//       debugPrint('[Chat] loadMoreHistory error: \$e');
//       if (mounted) setState(() {});
//     } finally {
//       _loadingHistory = false;
//     }
//   }

//   @override
//   void dispose() {
//     _scrollCtrl.removeListener(_onScroll);
//     _controller.dispose();
//     _scrollCtrl.dispose();
//     _focusNode.dispose();
//     _timeline?.cancelSubscriptions();
//     _audioRecorder.dispose();
//     super.dispose();
//   }

//   Future<void> _loadTimeline() async {
//     final client = ref.read(rawMatrixClientProvider);
//     if (client == null) return;

//     _room = client.getRoomById(widget.roomId);
//     if (_room == null) return;

//     // Seed ChatConfig from ZtChatConfig once on init
//     try {
//       final ztConfig = ref.read(ztChatConfigProvider);
//       ref.read(chatConfigProvider.notifier).update(ChatConfig(
//             historyCount: ztConfig.historyCount,
//             loadMoreThreshold: ztConfig.loadMoreThreshold,
//           ));
//     } catch (_) {
//       // ztChatConfigProvider not overridden — defaults used
//     }

//     final timeline = await _room!.getTimeline(
//       onUpdate: () {
//         if (!mounted) return;
//         // Only rebuild for new incoming messages, not history loads
//         if (!_loadingHistory) setState(() {});
//       },
//     );

//     if (!mounted) return;

//     // Set timeline immediately so spinner shows the list ASAP
//     _timeline = timeline;
//     _canLoadMore = true;
//     setState(() {});

//     // Load members in background — no blocking await
//     _room!.requestParticipants().then((_) {
//       if (mounted) setState(() {});
//     }).catchError((e) {
//       debugPrint('[Chat] requestParticipants error: \$e');
//     });

//     // Initial history fetch — this is the ONLY call on startup
//     await _loadMoreHistory();
//   }

//   void _scrollToBottom() {
//     WidgetsBinding.instance.addPostFrameCallback((_) {
//       if (_scrollCtrl.hasClients) {
//         _scrollCtrl.animateTo(
//           _scrollCtrl.position.maxScrollExtent,
//           duration: const Duration(milliseconds: 250),
//           curve: Curves.easeOut,
//         );
//       }
//     });
//   }

//   void _findFirstUnread() {
//     if (_room == null || _timeline == null) return;
//     final msgs = _messages;
//     if (msgs.isEmpty) return;

//     // Priority: private receipt > public receipt > fullyRead marker
//     final receiptState = _timeline!.room.receiptState;
//     final lastReadEventId = receiptState.global.ownPrivate?.eventId ??
//         receiptState.global.ownPublic?.eventId ??
//         receiptState.global.latestOwnReceipt?.eventId ??
//         (_room!.fullyRead.isNotEmpty ? _room!.fullyRead : null);

//     if (lastReadEventId == null) {
//       _firstUnreadIndex = 0;
//       return;
//     }

//     final lastReadIdx = msgs.indexWhere((e) => e.eventId == lastReadEventId);
//     if (lastReadIdx == -1 || lastReadIdx >= msgs.length - 1) {
//       _firstUnreadIndex = null; // fully read or marker not in current window
//       return;
//     }
//     _firstUnreadIndex = lastReadIdx + 1;
//     debugPrint(
//         '[Chat] firstUnread=$_firstUnreadIndex (after $lastReadEventId)');
//   }

//   void _scrollToFirstUnreadOrBottom() {
//     WidgetsBinding.instance.addPostFrameCallback((_) {
//       if (!_scrollCtrl.hasClients) return;
//       if (_firstUnreadIndex == null) {
//         _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
//         return;
//       }
//       final headerCount = !_canLoadMore ? 1 : 0;
//       final estimated = ((_firstUnreadIndex! + headerCount) * 72.0)
//           .clamp(0.0, _scrollCtrl.position.maxScrollExtent);
//       _scrollCtrl.jumpTo(estimated);
//     });
//   }

//   // ─── Recording ───────────────────────────────────────────

//   Future<void> _startRecording() async {
//     HapticFeedback.mediumImpact();
//     await _audioRecorder.start();
//     if (!mounted) return;
//     setState(() {
//       _isRecording = true;
//       _hasRecording = false;
//       _recordedPath = null;
//       _recordingSeconds = 0;
//     });
//     // Tick timer every second
//     _recordingTimer = Stream.periodic(const Duration(seconds: 1)).listen((_) {
//       if (mounted && _isRecording) {
//         setState(() => _recordingSeconds++);
//       }
//     });
//   }

//   Future<void> _stopRecording() async {
//     _recordingTimer?.cancel();
//     final path = await _audioRecorder.stop();
//     if (!mounted) return;
//     setState(() {
//       _isRecording = false;
//       _hasRecording = path != null;
//       _recordedPath = path;
//     });
//     HapticFeedback.lightImpact();
//   }

//   Future<void> _cancelRecording() async {
//     _recordingTimer?.cancel();
//     await _audioRecorder.cancel();
//     if (!mounted) return;
//     setState(() {
//       _isRecording = false;
//       _hasRecording = false;
//       _recordedPath = null;
//       _recordingSeconds = 0;
//     });
//   }

//   Future<void> _discardRecording() async {
//     if (_recordedPath != null) {
//       try {
//         await File(_recordedPath!).delete();
//       } catch (_) {}
//     }
//     setState(() {
//       _hasRecording = false;
//       _recordedPath = null;
//       _recordingSeconds = 0;
//     });
//   }

//   String _formatDuration(int seconds) {
//     final m = (seconds ~/ 60).toString().padLeft(2, '0');
//     final s = (seconds % 60).toString().padLeft(2, '0');
//     return '$m:$s';
//   }

//   // ─── Send ─────────────────────────────────────────────────

//   Future<void> _send() async {
//     final text = _controller.text.trim();
//     if (text.isEmpty || _room == null || _sending) return;
//     setState(() => _sending = true);
//     _controller.clear();
//     try {
//       if (_editingEventId != null) {
//         await _room!.sendTextEvent(text, editEventId: _editingEventId);
//         setState(() => _editingEventId = null);
//       } else if (_replyToEventId != null) {
//         final replyEvent = _timeline?.events.firstWhere(
//           (e) => e.eventId == _replyToEventId,
//           orElse: () => _timeline!.events.first,
//         );
//         await _room!.sendTextEvent(text, inReplyTo: replyEvent);
//         setState(() {
//           _replyToEventId = null;
//           _replyToBody = null;
//         });
//       } else {
//         await _room!.sendTextEvent(text);
//       }
//       _scrollToBottom();
//     } catch (e) {
//       if (mounted) {
//         _controller.text = text;
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(content: Text('Failed to send: $e')),
//         );
//       }
//     } finally {
//       if (mounted) setState(() => _sending = false);
//     }
//   }

//   Future<void> _sendAudio(String filePath) async {
//     if (_room == null || _sending) return;
//     setState(() => _sending = true);
//     try {
//       final file = File(filePath);
//       final bytes = await file.readAsBytes();
//       final matrixFile = matrix.MatrixAudioFile(
//         bytes: bytes,
//         name: 'voice_message.m4a',
//         mimeType: 'audio/m4a',
//       );
//       if (_replyToEventId != null) {
//         final replyEvent = _timeline?.events.firstWhere(
//           (e) => e.eventId == _replyToEventId,
//           orElse: () => _timeline!.events.first,
//         );
//         await _room!.sendFileEvent(matrixFile, inReplyTo: replyEvent);
//         setState(() {
//           _replyToEventId = null;
//           _replyToBody = null;
//         });
//       } else {
//         await _room!.sendFileEvent(matrixFile);
//       }
//       setState(() {
//         _hasRecording = false;
//         _recordedPath = null;
//         _recordingSeconds = 0;
//       });
//       _scrollToBottom();
//     } catch (e) {
//       if (mounted) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(content: Text('Failed to send audio: $e')),
//         );
//       }
//     } finally {
//       if (mounted) setState(() => _sending = false);
//     }
//   }

//   void _startReply(matrix.Event event) {
//     setState(() {
//       _replyToEventId = event.eventId;
//       _replyToBody = event.body;
//       _editingEventId = null;
//     });
//     WidgetsBinding.instance.addPostFrameCallback((_) {
//       if (mounted) _focusNode.requestFocus();
//     });
//   }

//   void _startEdit(matrix.Event event) {
//     setState(() {
//       _editingEventId = event.eventId;
//       _replyToEventId = null;
//       _replyToBody = null;
//     });
//     _controller.text = event.body;
//     WidgetsBinding.instance.addPostFrameCallback((_) {
//       if (mounted) _focusNode.requestFocus();
//     });
//   }

//   void _cancelCompose() {
//     setState(() {
//       _editingEventId = null;
//       _replyToEventId = null;
//       _replyToBody = null;
//     });
//     _controller.clear();
//   }

//   List<matrix.Event> get _messages {
//     if (_timeline == null) return [];
//     // .reversed → oldest-first; ListView is NOT reversed, scrolls top=old bottom=new
//     return _timeline!.events.reversed
//         .where((e) =>
//             e.type == matrix.EventTypes.Message &&
//             e.status != matrix.EventStatus.error)
//         .toList();
//   }

//   @override
//   Widget build(BuildContext context) {
//     final cs = Theme.of(context).colorScheme;
//     final myId = ref.read(rawMatrixClientProvider)?.userID ?? '';
//     final msgs = _messages;

//     return Scaffold(
//       backgroundColor: cs.surface,
//       appBar: _appBar(context, cs),
//       body: Column(children: [
//         Expanded(
//           child: _timeline == null
//               ? const Center(child: CircularProgressIndicator.adaptive())
//               : msgs.isEmpty
//                   ? _empty(cs)
//                   : Stack(children: [
//                       ListView.builder(
//                         controller: _scrollCtrl,
//                         padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
//                         itemCount: msgs.length + (!_canLoadMore ? 1 : 0),
//                         itemBuilder: (_, i) {
//                           // First item = "Beginning of conversation" when history exhausted
//                           if (!_canLoadMore && i == 0) {
//                             return Padding(
//                               padding: const EdgeInsets.symmetric(vertical: 16),
//                               child: Row(children: [
//                                 Expanded(
//                                     child: Divider(color: cs.outlineVariant)),
//                                 Padding(
//                                   padding: const EdgeInsets.symmetric(
//                                       horizontal: 12),
//                                   child: Text(
//                                     'Beginning of conversation',
//                                     style: TextStyle(
//                                         fontSize: 11,
//                                         color: cs.onSurfaceVariant),
//                                   ),
//                                 ),
//                                 Expanded(
//                                     child: Divider(color: cs.outlineVariant)),
//                               ]),
//                             );
//                           }
//                           final msgIndex = !_canLoadMore ? i - 1 : i;
//                           final event = msgs[msgIndex];
//                           final isMe = event.senderId == myId;
//                           final showDate = msgIndex == 0 ||
//                               !_sameDay(msgs[msgIndex - 1].originServerTs,
//                                   event.originServerTs);
//                           // Unread divider above the first unread message
//                           final showUnread = _firstUnreadIndex != null &&
//                               msgIndex == _firstUnreadIndex;
//                           return Column(children: [
//                             if (showDate)
//                               _dateDivider(event.originServerTs, cs),
//                             if (showUnread) _unreadDivider(cs),
//                             MessageBubble(
//                               event: event,
//                               isMe: isMe,
//                               room: _room!,
//                               onReply: () => _startReply(event),
//                               onEdit: isMe ? () => _startEdit(event) : null,
//                             ),
//                           ]);
//                         },
//                       ),
//                       // Scroll to bottom button
//                       if (_showScrollToBottom)
//                         Positioned(
//                           bottom: 12,
//                           right: 12,
//                           child: AnimatedOpacity(
//                             opacity: _showScrollToBottom ? 1.0 : 0.0,
//                             duration: const Duration(milliseconds: 200),
//                             child: GestureDetector(
//                               onTap: _scrollToBottom,
//                               child: Container(
//                                 width: 38,
//                                 height: 38,
//                                 decoration: BoxDecoration(
//                                   color: cs.surface,
//                                   shape: BoxShape.circle,
//                                   boxShadow: [
//                                     BoxShadow(
//                                       color: Colors.black.withOpacity(0.12),
//                                       blurRadius: 6,
//                                       offset: const Offset(0, 2),
//                                     ),
//                                   ],
//                                 ),
//                                 child: Icon(
//                                   Icons.keyboard_arrow_down_rounded,
//                                   color: cs.primary,
//                                   size: 22,
//                                 ),
//                               ),
//                             ),
//                           ),
//                         ),
//                     ]),
//         ),
//         if (_editingEventId != null || _replyToEventId != null) _contextBar(cs),
//         _inputBar(cs),
//       ]),
//     );
//   }

//   PreferredSizeWidget _appBar(BuildContext context, ColorScheme cs) => AppBar(
//         backgroundColor: cs.surface,
//         surfaceTintColor: Colors.transparent,
//         elevation: 0,
//         titleSpacing: 0,
// automaticallyImplyLeading: false  ,
    
//         title: Padding(
//           padding: const EdgeInsets.all(8.0),
//           child: Row(children: [
//             RoomAvatar(
//               isDirect: _room?.isDirectChat ?? false,
//               displayName: widget.roomName ?? '',
//               avatarUrl: widget.roomAvatar,
//             ),
//             const SizedBox(width: 10),
//             Expanded(
//               child:
//                   Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
//                 Text(widget.roomName ?? 'Chat',
//                     style: const TextStyle(
//                         fontSize: 16, fontWeight: FontWeight.w600),
//                     overflow: TextOverflow.ellipsis),
//                 Text(
//                   _room?.isDirectChat == true
//                       ? 'Direct message'
//                       : '${_room?.membership.index ?? 0} members',
//                   style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
//                 ),
//               ]),
//             ),
//           ]),
//         ),
//       );

//   Widget _empty(ColorScheme cs) => Center(
//         child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
//           Icon(Icons.chat_bubble_outline, size: 56, color: cs.outlineVariant),
//           const SizedBox(height: 12),
//           Text('No messages yet', style: TextStyle(color: cs.onSurfaceVariant)),
//           const SizedBox(height: 4),
//           Text('Say hello!',
//               style: TextStyle(fontSize: 12, color: cs.outlineVariant)),
//         ]),
//       );

//   Widget _dateDivider(DateTime dt, ColorScheme cs) => Padding(
//         padding: const EdgeInsets.symmetric(vertical: 12),
//         child: Row(children: [
//           Expanded(child: Divider(color: cs.outlineVariant)),
//           Padding(
//             padding: const EdgeInsets.symmetric(horizontal: 12),
//             child: Text(TimestampFormatter.formatDate(dt),
//                 style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
//           ),
//           Expanded(child: Divider(color: cs.outlineVariant)),
//         ]),
//       );

//   Widget _contextBar(ColorScheme cs) => Container(
//         color: cs.surfaceContainerHighest,
//         padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
//         child: Row(children: [
//           Icon(_editingEventId != null ? Icons.edit : Icons.reply,
//               size: 16, color: cs.primary),
//           const SizedBox(width: 8),
//           Expanded(
//             child: Text(
//               _editingEventId != null
//                   ? 'Editing message'
//                   : 'Replying to: ${_replyToBody ?? ''}',
//               style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
//               overflow: TextOverflow.ellipsis,
//             ),
//           ),
//           IconButton(
//             icon: const Icon(Icons.close, size: 18),
//             onPressed: _cancelCompose,
//             padding: EdgeInsets.zero,
//             constraints: const BoxConstraints(),
//           ),
//         ]),
//       );

//   // ─── Input bar ────────────────────────────────────────────

//   Widget _inputBar(ColorScheme cs) {
//     // Show recording-in-progress bar
//     if (_isRecording) return _recordingBar(cs);

//     // Show recorded preview bar (send or delete)
//     if (_hasRecording) return _recordedPreviewBar(cs);

//     // Normal input
//     return SafeArea(
//       child: Container(
//         decoration: BoxDecoration(
//           color: cs.surface,
//           boxShadow: [
//             BoxShadow(
//               color: Colors.black.withOpacity(0.06),
//               blurRadius: 8,
//               offset: const Offset(0, -2),
//             )
//           ],
//         ),
//         padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
//         child: Row(children: [
//           Expanded(
//             child: TextField(
//               controller: _controller,
//               focusNode: _focusNode,
//               minLines: 1,
//               maxLines: 5,
//               textCapitalization: TextCapitalization.sentences,
//               decoration: InputDecoration(
//                 hintText: 'Message…',
//                 filled: true,
//                 fillColor: cs.surfaceContainerHighest,
//                 border: OutlineInputBorder(
//                   borderRadius: BorderRadius.circular(24),
//                   borderSide: BorderSide.none,
//                 ),
//                 contentPadding:
//                     const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
//               ),
//               onSubmitted: (_) => _send(),
//             ),
//           ),
//           const SizedBox(width: 8),
//           _sending
//               ? const SizedBox(
//                   width: 44,
//                   height: 44,
//                   child: Center(
//                     child: SizedBox(
//                       width: 22,
//                       height: 22,
//                       child: CircularProgressIndicator(strokeWidth: 2),
//                     ),
//                   ),
//                 )
//               : ValueListenableBuilder<TextEditingValue>(
//                   valueListenable: _controller,
//                   builder: (_, value, __) {
//                     if (value.text.trim().isNotEmpty) {
//                       return Material(
//                         color: cs.primary,
//                         borderRadius: BorderRadius.circular(22),
//                         child: InkWell(
//                           borderRadius: BorderRadius.circular(22),
//                           onTap: _send,
//                           child: const SizedBox(
//                             width: 44,
//                             height: 44,
//                             child: Icon(Icons.send_rounded,
//                                 color: Colors.white, size: 20),
//                           ),
//                         ),
//                       );
//                     }
//                     // Mic button — tap to start, tap again to stop
//                     return GestureDetector(
//                       onTap: _startRecording,
//                       child: Material(
//                         color: cs.primary,
//                         borderRadius: BorderRadius.circular(22),
//                         child: const SizedBox(
//                           width: 44,
//                           height: 44,
//                           child: Icon(Icons.mic, color: Colors.white, size: 22),
//                         ),
//                       ),
//                     );
//                   },
//                 ),
//         ]),
//       ),
//     );
//   }

//   /// Bar shown while actively recording
//   Widget _recordingBar(ColorScheme cs) => SafeArea(
//         child: Container(
//           decoration: BoxDecoration(
//             color: cs.surface,
//             boxShadow: [
//               BoxShadow(
//                 color: Colors.black.withOpacity(0.06),
//                 blurRadius: 8,
//                 offset: const Offset(0, -2),
//               )
//             ],
//           ),
//           padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
//           child: Row(children: [
//             // Cancel
//             GestureDetector(
//               onTap: _cancelRecording,
//               child: Container(
//                 width: 40,
//                 height: 40,
//                 decoration: BoxDecoration(
//                   color: cs.errorContainer,
//                   shape: BoxShape.circle,
//                 ),
//                 child: Icon(Icons.delete_outline,
//                     color: cs.onErrorContainer, size: 20),
//               ),
//             ),
//             const SizedBox(width: 12),
//             // Waveform placeholder + timer
//             Expanded(
//               child: Row(children: [
//                 _PulsingDot(color: cs.error),
//                 const SizedBox(width: 8),
//                 Text(
//                   _formatDuration(_recordingSeconds),
//                   style: TextStyle(
//                       fontSize: 16,
//                       fontWeight: FontWeight.w600,
//                       color: cs.error),
//                 ),
//                 const SizedBox(width: 8),
//                 Expanded(
//                   child: _WaveformPlaceholder(color: cs.error),
//                 ),
//               ]),
//             ),
//             const SizedBox(width: 12),
//             // Stop (produces preview)
//             GestureDetector(
//               onTap: _stopRecording,
//               child: Container(
//                 width: 48,
//                 height: 48,
//                 decoration: BoxDecoration(
//                   color: cs.error,
//                   shape: BoxShape.circle,
//                 ),
//                 child: const Icon(Icons.stop_rounded,
//                     color: Colors.white, size: 24),
//               ),
//             ),
//           ]),
//         ),
//       );

//   /// Bar shown after recording is done — send or discard
//   Widget _recordedPreviewBar(ColorScheme cs) => SafeArea(
//         child: Container(
//           decoration: BoxDecoration(
//             color: cs.surface,
//             boxShadow: [
//               BoxShadow(
//                 color: Colors.black.withOpacity(0.06),
//                 blurRadius: 8,
//                 offset: const Offset(0, -2),
//               )
//             ],
//           ),
//           padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
//           child: Row(children: [
//             // Delete recording
//             GestureDetector(
//               onTap: _discardRecording,
//               child: Container(
//                 width: 40,
//                 height: 40,
//                 decoration: BoxDecoration(
//                   color: cs.errorContainer,
//                   shape: BoxShape.circle,
//                 ),
//                 child: Icon(Icons.delete_outline,
//                     color: cs.onErrorContainer, size: 20),
//               ),
//             ),
//             const SizedBox(width: 12),
//             // Preview info
//             Expanded(
//               child: Row(children: [
//                 Icon(Icons.mic, color: cs.primary, size: 20),
//                 const SizedBox(width: 8),
//                 Text(
//                   'Voice message · ${_formatDuration(_recordingSeconds)}',
//                   style: TextStyle(
//                       fontSize: 14,
//                       fontWeight: FontWeight.w500,
//                       color: cs.onSurface),
//                 ),
//               ]),
//             ),
//             const SizedBox(width: 12),
//             // Send
//             _sending
//                 ? const SizedBox(
//                     width: 48,
//                     height: 48,
//                     child: Center(
//                       child: SizedBox(
//                           width: 24,
//                           height: 24,
//                           child: CircularProgressIndicator(strokeWidth: 2)),
//                     ),
//                   )
//                 : GestureDetector(
//                     onTap: () {
//                       if (_recordedPath != null) _sendAudio(_recordedPath!);
//                     },
//                     child: Container(
//                       width: 48,
//                       height: 48,
//                       decoration: BoxDecoration(
//                         color: cs.primary,
//                         shape: BoxShape.circle,
//                       ),
//                       child: const Icon(Icons.send_rounded,
//                           color: Colors.white, size: 22),
//                     ),
//                   ),
//           ]),
//         ),
//       );

//   Widget _unreadDivider(ColorScheme cs) => Padding(
//         padding: const EdgeInsets.symmetric(vertical: 8),
//         child: Row(children: [
//           Expanded(child: Divider(color: cs.primary.withOpacity(0.4))),
//           Padding(
//             padding: const EdgeInsets.symmetric(horizontal: 12),
//             child: Text(
//               'Unread messages',
//               style: TextStyle(
//                 fontSize: 11,
//                 fontWeight: FontWeight.w600,
//                 color: cs.primary,
//               ),
//             ),
//           ),
//           Expanded(child: Divider(color: cs.primary.withOpacity(0.4))),
//         ]),
//       );

//   bool _sameDay(DateTime a, DateTime b) =>
//       a.year == b.year && a.month == b.month && a.day == b.day;
// }

// // ─── Helper widgets ───────────────────────────────────────

// class _PulsingDot extends StatefulWidget {
//   final Color color;
//   const _PulsingDot({required this.color});

//   @override
//   State<_PulsingDot> createState() => _PulsingDotState();
// }

// class _PulsingDotState extends State<_PulsingDot>
//     with SingleTickerProviderStateMixin {
//   late final AnimationController _ctrl;

//   @override
//   void initState() {
//     super.initState();
//     _ctrl = AnimationController(
//       vsync: this,
//       duration: const Duration(milliseconds: 800),
//     )..repeat(reverse: true);
//   }

//   @override
//   void dispose() {
//     _ctrl.dispose();
//     super.dispose();
//   }

//   @override
//   Widget build(BuildContext context) => FadeTransition(
//         opacity: _ctrl,
//         child: Container(
//           width: 10,
//           height: 10,
//           decoration:
//               BoxDecoration(color: widget.color, shape: BoxShape.circle),
//         ),
//       );
// }

// class _WaveformPlaceholder extends StatefulWidget {
//   final Color color;
//   const _WaveformPlaceholder({required this.color});

//   @override
//   State<_WaveformPlaceholder> createState() => _WaveformPlaceholderState();
// }

// class _WaveformPlaceholderState extends State<_WaveformPlaceholder>
//     with SingleTickerProviderStateMixin {
//   late final AnimationController _ctrl;

//   @override
//   void initState() {
//     super.initState();
//     _ctrl = AnimationController(
//       vsync: this,
//       duration: const Duration(milliseconds: 600),
//     )..repeat(reverse: true);
//   }

//   @override
//   void dispose() {
//     _ctrl.dispose();
//     super.dispose();
//   }

//   @override
//   Widget build(BuildContext context) => AnimatedBuilder(
//         animation: _ctrl,
//         builder: (_, __) => Row(
//           mainAxisAlignment: MainAxisAlignment.spaceEvenly,
//           crossAxisAlignment: CrossAxisAlignment.center,
//           children: List.generate(12, (i) {
//             final phase = (i / 12 + _ctrl.value) % 1.0;
//             final h = 4.0 + 16.0 * (0.5 - (phase - 0.5).abs()) * 2;
//             return Container(
//               width: 3,
//               height: h.clamp(4.0, 20.0),
//               decoration: BoxDecoration(
//                 color: widget.color.withOpacity(0.7),
//                 borderRadius: BorderRadius.circular(2),
//               ),
//             );
//           }),
//         ),
//       );
// }
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get_it/get_it.dart';
import 'package:zt_lib_chat/src/audio/audio_recorder_service.dart';
import 'package:zt_lib_chat/src/chat/abstractions/chat_message.dart';
import 'package:zt_lib_chat/src/chat/providers/chat_provider_interface.dart';
import 'package:zt_lib_chat/src/chat/presentation/widgets/helperwidget.dart';
import 'package:zt_lib_chat/src/providers/chat_config_provider.dart';
import 'package:zt_lib_chat/src/providers/chat_session_provider.dart';
import 'package:zt_lib_chat/src/ui/chat/message_bubble.dart';
import 'package:zt_lib_chat/src/ui/rooms/room_avatar.dart';
import 'package:zt_lib_chat/src/ui/rooms/timestamp_formatter.dart';

class ChatRoomScreen extends ConsumerStatefulWidget {
  final String roomId;
  final String? roomName;
  final String? roomAvatar;
  final bool isDirect;
  final void Function(String roomId)? onNewRoom;

  const ChatRoomScreen({
    super.key,
    required this.roomId,
    this.roomName,
    this.roomAvatar,
    this.isDirect = false,
    this.onNewRoom,
  });

  @override
  ConsumerState<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends ConsumerState<ChatRoomScreen> {
  // ── Services ───────────────────────────────────────────
  late final ChatProviderInterface _chat;
  final _audioRecorder = AudioRecorderService();

  // ── Controllers ────────────────────────────────────────
  final _controller = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _focusNode = FocusNode();

  // ── Message state ──────────────────────────────────────
  List<ChatMessage> _messages = [];
  bool _loadingHistory = false;
  bool _canLoadMore = true;
  bool _initialized = false;

  // ── UI state ───────────────────────────────────────────
  bool _sending = false;
  bool _showScrollToBottom = false;
  int? _firstUnreadIndex;

  // ── Compose state ──────────────────────────────────────
  String? _editingEventId;
  String? _replyToId;
  String? _replyToBody;

  // ── Recording state ────────────────────────────────────
  bool _isRecording = false;
  bool _hasRecording = false;
  String? _recordedPath;
  int _recordingSeconds = 0;
  dynamic _recordingTimer;

  // ── Stream ─────────────────────────────────────────────
  Stream<List<ChatMessage>>? _messageStream;

  @override
  void initState() {
    super.initState();
    _chat = GetIt.I<ChatProviderInterface>();
    _scrollCtrl.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _loadInitial();
      _findFirstUnread();
      _scrollToFirstUnreadOrBottom();
      await _chat.markRoomAsRead(widget.roomId);
    });
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _controller.dispose();
    _scrollCtrl.dispose();
    _focusNode.dispose();
    _audioRecorder.dispose();
    super.dispose();
  }

  // ── Init ───────────────────────────────────────────────
Future<void> _loadInitial() async {
    // Seed config
    try {
      final ztConfig = ref.read(ztChatConfigProvider);
      ref.read(chatConfigProvider.notifier).update(ChatConfig(
            historyCount: ztConfig.historyCount,
            loadMoreThreshold: ztConfig.loadMoreThreshold,
            historyRoomCount: ztConfig.historyRoomCount,
          ));
    } catch (_) {}

    // ✅ Subscribe to the stream FIRST — before loadMessages opens the timeline.
    // This guarantees messagesStream() sets up onUpdate before any sends happen.
    _messageStream = _chat.messagesStream(widget.roomId);
    _messageStream?.listen((msgs) {
      if (!mounted) return;
      setState(() => _messages = msgs);
    });

    final msgs = await _chat.loadMessages(
      widget.roomId,
      limit: ref.read(chatConfigProvider).historyCount,
    );

    if (!mounted) return;
    setState(() {
      _messages = msgs;
      _initialized = true;
    });
  }
  // ── Scroll ─────────────────────────────────────────────
// ─── In _ChatRoomScreenState ───────────────────────────────────────────────
//
// Replace _loadMoreHistory and _onScroll with these versions.
// The key insight: loadMoreHistory() pushes new messages via the stream,
// so _messages is updated by the stream listener — not by awaiting loadMoreHistory.
// We must capture counts and scroll anchors carefully around that async gap.

  void _onScroll() {
    final pos = _scrollCtrl.position;
    if (pos.maxScrollExtent <= 0) return;

    final isNearBottom = pos.pixels >= pos.maxScrollExtent - 100;
    if (_showScrollToBottom == isNearBottom) {
      setState(() => _showScrollToBottom = !isNearBottom);
    }

    if (isNearBottom) {
      _chat.markRoomAsRead(widget.roomId);
    }

    if (!_canLoadMore || _loadingHistory) return;
    final threshold = ref.read(chatConfigProvider).loadMoreThreshold;
    if (pos.pixels <= threshold) _loadMoreHistory();
  }

  Future<void> _loadMoreHistory() async {
    if (_loadingHistory || !_canLoadMore) return;
    _loadingHistory = true;

    final countBefore = _messages.length;

    // ✅ Snapshot scroll state BEFORE the async call that will trigger
    // the stream listener → setState → list rebuild
    final anchorOffset =
        _scrollCtrl.hasClients ? _scrollCtrl.position.pixels : 0.0;
    final oldMax =
        _scrollCtrl.hasClients ? _scrollCtrl.position.maxScrollExtent : 0.0;

    // This call pushes updates through messagesStream → our listener → setState
    await _chat.loadMoreHistory(
      widget.roomId,
      limit: ref.read(chatConfigProvider).historyCount,
    );

    // Give the stream listener one frame to update _messages
    await Future.microtask(() {});

    if (!mounted) {
      _loadingHistory = false;
      return;
    }

    final countAfter = _messages.length;
    final newCount = countAfter - countBefore;

    if (newCount == 0) {
      _canLoadMore = false;
      if (mounted) setState(() {});
      _loadingHistory = false;
      return;
    }

    // ✅ Restore scroll anchor after the list has been rebuilt with new items.
    // addedHeight = how much the list grew upward (new items prepended at top).
    // We jump by that delta so the viewport stays on the same message.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollCtrl.hasClients) return;
      final newMax = _scrollCtrl.position.maxScrollExtent;
      final addedHeight = newMax - oldMax;
      _scrollCtrl.jumpTo(
        (anchorOffset + addedHeight).clamp(0.0, newMax),
      );
    });

    _loadingHistory = false;
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _findFirstUnread() {
    if (_messages.isEmpty) return;
    // Messages are oldest-first; find first unread from the end
    // For now, treat all as read since markRoomAsRead is called on open
    _firstUnreadIndex = null;
  }

  void _scrollToFirstUnreadOrBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      if (_firstUnreadIndex == null) {
        _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
        return;
      }
      final estimated = (_firstUnreadIndex! * 72.0)
          .clamp(0.0, _scrollCtrl.position.maxScrollExtent);
      _scrollCtrl.jumpTo(estimated);
    });
  }

  // ── Send ───────────────────────────────────────────────

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    _controller.clear();

    try {
      await _chat.sendText(
        widget.roomId,
        text,
        replyToId: _replyToId,
        editOfId: _editingEventId,
      );
      setState(() {
        _editingEventId = null;
        _replyToId = null;
        _replyToBody = null;
      });
      _scrollToBottom();
      await _chat.markRoomAsRead(widget.roomId);
    } catch (e) {
      if (mounted) {
        _controller.text = text;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _sendAudio(String filePath) async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      await _chat.sendAudio(widget.roomId, filePath);
      setState(() {
        _hasRecording = false;
        _recordedPath = null;
        _recordingSeconds = 0;
        _replyToId = null;
        _replyToBody = null;
      });
      _scrollToBottom();
      await _chat.markRoomAsRead(widget.roomId);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send audio: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  // ── Compose actions ────────────────────────────────────

  void _startReply(ChatMessage msg) {
    setState(() {
      _replyToId = msg.id;
      _replyToBody = msg.body;
      _editingEventId = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  void _startEdit(ChatMessage msg) {
    setState(() {
      _editingEventId = msg.id;
      _replyToId = null;
      _replyToBody = null;
    });
    _controller.text = msg.body;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  void _cancelCompose() {
    setState(() {
      _editingEventId = null;
      _replyToId = null;
      _replyToBody = null;
    });
    _controller.clear();
  }

  // ── Recording ──────────────────────────────────────────

  Future<void> _startRecording() async {
    HapticFeedback.mediumImpact();
    await _audioRecorder.start();
    if (!mounted) return;
    setState(() {
      _isRecording = true;
      _hasRecording = false;
      _recordedPath = null;
      _recordingSeconds = 0;
    });
    _recordingTimer = Stream.periodic(const Duration(seconds: 1)).listen((_) {
      if (mounted && _isRecording) setState(() => _recordingSeconds++);
    });
  }

  Future<void> _stopRecording() async {
    _recordingTimer?.cancel();
    final path = await _audioRecorder.stop();
    if (!mounted) return;
    setState(() {
      _isRecording = false;
      _hasRecording = path != null;
      _recordedPath = path;
    });
    HapticFeedback.lightImpact();
  }

  Future<void> _cancelRecording() async {
    _recordingTimer?.cancel();
    await _audioRecorder.cancel();
    if (!mounted) return;
    setState(() {
      _isRecording = false;
      _hasRecording = false;
      _recordedPath = null;
      _recordingSeconds = 0;
    });
  }

  Future<void> _discardRecording() async {
    if (_recordedPath != null) {
      try {
        await File(_recordedPath!).delete();
      } catch (_) {}
    }
    setState(() {
      _hasRecording = false;
      _recordedPath = null;
      _recordingSeconds = 0;
    });
  }

  String _formatDuration(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  // ── Build ──────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final msgs = _messages;

    return Scaffold(
      backgroundColor: cs.surface,
      appBar: _appBar(context, cs),
      body: Column(children: [
        Expanded(
          child: !_initialized
              ? const Center(child: CircularProgressIndicator.adaptive())
              : msgs.isEmpty
                  ? _empty(cs)
                  : Stack(children: [
                      ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                        itemCount: msgs.length + (!_canLoadMore ? 1 : 0),
                        itemBuilder: (_, i) {
                          if (!_canLoadMore && i == 0) {
                            return _beginningDivider(cs);
                          }
                          final msgIndex = !_canLoadMore ? i - 1 : i;
                          final msg = msgs[msgIndex];
                          final showDate = msgIndex == 0 ||
                              !_sameDay(
                                msgs[msgIndex - 1].timestamp,
                                msg.timestamp,
                              );
                          final showUnread = _firstUnreadIndex != null &&
                              msgIndex == _firstUnreadIndex;

                          return Column(children: [
                            if (showDate) _dateDivider(msg.timestamp, cs),
                            if (showUnread) _unreadDivider(cs),
                            // ✅ MessageBubble now takes ChatMessage — no Matrix types
                      MessageBubble(
                              message: msg,
                              currentUserId: _chat.currentUserId ??
                                  '', // ✅ from ChatProviderInterface
                              isDirect: widget.isDirect,
                              onReply: () => _startReply(msg),
                              onEdit: msg.canEdit(_chat.currentUserId ?? '')
                                  ? () => _startEdit(msg)
                                  : null,
                              onDelete: msg.canDelete(_chat.currentUserId ?? '')
                                  ? () =>
                                      _chat.deleteMessage(widget.roomId, msg.id)
                                  : null,
                            ),
                          ]);
                        },
                      ),
                      if (_showScrollToBottom)
                        Positioned(
                          bottom: 12,
                          right: 12,
                          child: AnimatedOpacity(
                            opacity: _showScrollToBottom ? 1.0 : 0.0,
                            duration: const Duration(milliseconds: 200),
                            child: GestureDetector(
                              onTap: _scrollToBottom,
                              child: Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: cs.surface,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.12),
                                      blurRadius: 6,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  color: cs.primary,
                                  size: 22,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ]),
        ),
        if (_editingEventId != null || _replyToId != null) _contextBar(cs),
        _inputBar(cs),
      ]),
    );
  }

  // ── App bar ────────────────────────────────────────────

  PreferredSizeWidget _appBar(BuildContext context, ColorScheme cs) => AppBar(
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 0,
        automaticallyImplyLeading: false,
        title: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Row(children: [
            RoomAvatar(
              isDirect: widget.isDirect,
              displayName: widget.roomName ?? '',
              avatarUrl: widget.roomAvatar,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.roomName ?? 'Chat',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      widget.isDirect ? 'Direct message' : 'Group',
                      style:
                          TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                    ),
                  ]),
            ),
          ]),
        ),
      );

  // ── Empty / dividers ───────────────────────────────────

  Widget _empty(ColorScheme cs) => Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.chat_bubble_outline, size: 56, color: cs.outlineVariant),
          const SizedBox(height: 12),
          Text('No messages yet', style: TextStyle(color: cs.onSurfaceVariant)),
          const SizedBox(height: 4),
          Text('Say hello!',
              style: TextStyle(fontSize: 12, color: cs.outlineVariant)),
        ]),
      );

  Widget _beginningDivider(ColorScheme cs) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(children: [
          Expanded(child: Divider(color: cs.outlineVariant)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text('Beginning of conversation',
                style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
          ),
          Expanded(child: Divider(color: cs.outlineVariant)),
        ]),
      );

  Widget _dateDivider(DateTime dt, ColorScheme cs) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          Expanded(child: Divider(color: cs.outlineVariant)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(TimestampFormatter.formatDate(dt),
                style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
          ),
          Expanded(child: Divider(color: cs.outlineVariant)),
        ]),
      );

  Widget _unreadDivider(ColorScheme cs) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          Expanded(child: Divider(color: cs.primary.withOpacity(0.4))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text('Unread messages',
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: cs.primary)),
          ),
          Expanded(child: Divider(color: cs.primary.withOpacity(0.4))),
        ]),
      );

  Widget _contextBar(ColorScheme cs) => Container(
        color: cs.surfaceContainerHighest,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(children: [
          Icon(_editingEventId != null ? Icons.edit : Icons.reply,
              size: 16, color: cs.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _editingEventId != null
                  ? 'Editing message'
                  : 'Replying to: ${_replyToBody ?? ''}',
              style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 18),
            onPressed: _cancelCompose,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ]),
      );

  // ── Input bar ──────────────────────────────────────────

  Widget _inputBar(ColorScheme cs) {
    if (_isRecording) return _recordingBar(cs);
    if (_hasRecording) return _recordedPreviewBar(cs);

    return SafeArea(
      child: Container(
        decoration: BoxDecoration(
          color: cs.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 8,
              offset: const Offset(0, -2),
            )
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _controller,
              focusNode: _focusNode,
              minLines: 1,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Message…',
                filled: true,
                fillColor: cs.surfaceContainerHighest,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
              onSubmitted: (_) => _send(),
            ),
          ),
          const SizedBox(width: 8),
          _sending
              ? const SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(
                      child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2))))
              : ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _controller,
                  builder: (_, value, __) {
                    if (value.text.trim().isNotEmpty) {
                      return Material(
                        color: cs.primary,
                        borderRadius: BorderRadius.circular(22),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(22),
                          onTap: _send,
                          child: const SizedBox(
                            width: 44,
                            height: 44,
                            child: Icon(Icons.send_rounded,
                                color: Colors.white, size: 20),
                          ),
                        ),
                      );
                    }
                    return GestureDetector(
                      onTap: _startRecording,
                      child: Material(
                        color: cs.primary,
                        borderRadius: BorderRadius.circular(22),
                        child: const SizedBox(
                          width: 44,
                          height: 44,
                          child: Icon(Icons.mic, color: Colors.white, size: 22),
                        ),
                      ),
                    );
                  },
                ),
        ]),
      ),
    );
  }

  Widget _recordingBar(ColorScheme cs) => SafeArea(
        child: Container(
          decoration: BoxDecoration(
            color: cs.surface,
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 8,
                  offset: const Offset(0, -2))
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(children: [
            GestureDetector(
              onTap: _cancelRecording,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                    color: cs.errorContainer, shape: BoxShape.circle),
                child: Icon(Icons.delete_outline,
                    color: cs.onErrorContainer, size: 20),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Row(children: [
                PulsingDot(color: cs.error),
                const SizedBox(width: 8),
                Text(_formatDuration(_recordingSeconds),
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: cs.error)),
                const SizedBox(width: 8),
                Expanded(child: WaveformPlaceholder(color: cs.error)),
              ]),
            ),
            const SizedBox(width: 12),
            GestureDetector(
              onTap: _stopRecording,
              child: Container(
                width: 48,
                height: 48,
                decoration:
                    BoxDecoration(color: cs.error, shape: BoxShape.circle),
                child: const Icon(Icons.stop_rounded,
                    color: Colors.white, size: 24),
              ),
            ),
          ]),
        ),
      );

  Widget _recordedPreviewBar(ColorScheme cs) => SafeArea(
        child: Container(
          decoration: BoxDecoration(
            color: cs.surface,
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 8,
                  offset: const Offset(0, -2))
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(children: [
            GestureDetector(
              onTap: _discardRecording,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                    color: cs.errorContainer, shape: BoxShape.circle),
                child: Icon(Icons.delete_outline,
                    color: cs.onErrorContainer, size: 20),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Row(children: [
                Icon(Icons.mic, color: cs.primary, size: 20),
                const SizedBox(width: 8),
                Text('Voice message · ${_formatDuration(_recordingSeconds)}',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: cs.onSurface)),
              ]),
            ),
            const SizedBox(width: 12),
            _sending
                ? const SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                        child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2))))
                : GestureDetector(
                    onTap: () {
                      if (_recordedPath != null) _sendAudio(_recordedPath!);
                    },
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                          color: cs.primary, shape: BoxShape.circle),
                      child: const Icon(Icons.send_rounded,
                          color: Colors.white, size: 22),
                    ),
                  ),
          ]),
        ),
      );

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
