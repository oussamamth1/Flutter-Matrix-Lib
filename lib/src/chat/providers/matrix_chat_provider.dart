import 'dart:async';
import 'dart:io';

import 'package:matrix/matrix.dart' as matrix;
import 'package:path_provider/path_provider.dart';
import 'package:zt_lib_chat/src/chat/abstractions/chat_message.dart';
import 'package:zt_lib_chat/src/chat/abstractions/chat_room.dart';
import 'package:zt_lib_chat/src/chat/providers/chat_provider_interface.dart';

import 'package:zt_lib_chat/src/internal/logging.dart';
import 'package:zt_lib_chat/src/matrix/matrix_client_service.dart';
import 'package:zt_lib_chat/zt_lib_chat.dart';

class MatrixChatProvider implements ChatProviderInterface {
  final MatrixClientService _matrix = MatrixClientService();

  // ── Timelines cache ────────────────────────────────────
  // Keep open timelines so we can push history & stream events
  final Map<String, matrix.Timeline> _timelines = {};
  final Map<String, StreamController<List<ChatMessage>>> _messageControllers =
      {};
  @override
  String? get currentUserId =>
      _matrix.isInitialized ? _matrix.client.userID : null;
  // ── Mappers ────────────────────────────────────────────

  ChatMessage _toMessage(matrix.Event e) {
    String? audioUrl;
    int? audioDurationMs;

    if (e.messageType == matrix.MessageTypes.Audio) {
      // Matrix stores the URL in content['url'] (mxc:// URI)
      final mxcUrl = e.content.tryGet<String>('url');
      if (mxcUrl != null) {
        audioUrl = Uri.parse(mxcUrl).getDownloadUri(_matrix.client).toString();
      }
      // Duration is in content['info']['duration'] (milliseconds)
      audioDurationMs =
          e.content.tryGetMap<String, Object?>('info')?.tryGet<int>('duration');
    }

    return ChatMessage(
      id: e.eventId,
      body: e.body,
      senderId: e.senderId,
      timestamp: e.originServerTs,
      type: _mapType(e),
      replyToId: e.relationshipEventId,
      status: _mapStatus(e.status),
      audioUrl: audioUrl, // ✅ now populated
      audioDurationMs:
          audioDurationMs, // ✅ bonus: slider shows correct duration
    );
  }

  ChatMessageType _mapType(matrix.Event e) {
    if (e.messageType == matrix.MessageTypes.Audio)
      return ChatMessageType.audio;
    if (e.messageType == matrix.MessageTypes.Image)
      return ChatMessageType.image;
    if (e.messageType == matrix.MessageTypes.File) return ChatMessageType.file;
    return ChatMessageType.text;
  }

  ChatMessageStatus _mapStatus(matrix.EventStatus s) {
    if (s == matrix.EventStatus.sending) return ChatMessageStatus.sending;
    if (s == matrix.EventStatus.error) return ChatMessageStatus.error;
    return ChatMessageStatus.sent;
  }

  ChatRoom _toRoom(matrix.Room r) => ChatRoom(
        id: r.id,
        name: r.getLocalizedDisplayname(),
        avatarUrl: r.avatar?.toString(),
        isDirect: r.isDirectChat,
        isEncrypted: r.encrypted,
        unreadCount: r.notificationCount,
        lastActivity: r.lastEvent?.originServerTs,
        lastMessage: r.lastEvent != null ? _toMessage(r.lastEvent!) : null,
      );

  List<ChatMessage> _filteredMessages(matrix.Timeline timeline) =>
      timeline.events.reversed
          .where((e) =>
              e.type == matrix.EventTypes.Message &&
              e.status != matrix.EventStatus.error)
          .map(_toMessage)
          .toList();

  // ── Lifecycle ──────────────────────────────────────────
  @override
  Future<bool> init() async {
    // Clean slate — clear any stale timelines/controllers from previous session
    for (final t in _timelines.values) {
      t.cancelSubscriptions();
    }
    _timelines.clear();

    for (final c in _messageControllers.values) {
      await c.close();
    }
    _messageControllers.clear();

    // Delegates to MatrixClientService.init() which has all the guard logic
    // (_initialized check, _initInFlight guard, token probe, boot)
    return _matrix.init();
  }

  @override
  Future<void> dispose() async {
    // Cancel all timeline subscriptions
    for (final t in _timelines.values) {
      t.cancelSubscriptions();
    }
    _timelines.clear();

    // Close all stream controllers
    for (final c in _messageControllers.values) {
      await c.close();
    }
    _messageControllers.clear();

    await _matrix.reset();
  }
  @override
  Future<String> downloadAudio(String roomId, String messageId) async {
    final timeline = _timelines[roomId];
    if (timeline == null) {
      throw StateError('[MatrixChatProvider] No timeline for room: $roomId');
    }

    final event = timeline.events.firstWhere(
      (e) => e.eventId == messageId,
      orElse: () =>
          throw StateError('[MatrixChatProvider] Event not found: $messageId'),
    );

    // downloadAndDecryptAttachment handles both encrypted and plain rooms
    final matrixFile = await event.downloadAndDecryptAttachment();

    final tempDir = await getTemporaryDirectory();
    final safeName = messageId.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
    final tempFile = File('${tempDir.path}/voice_$safeName.m4a');
    await tempFile.writeAsBytes(matrixFile.bytes);

    chatLog('[MatrixChatProvider] audio cached at: ${tempFile.path}');
    return tempFile.path;
  }

  // ── Rooms ──────────────────────────────────────────────

  @override
  List<ChatRoom> getRooms() => _matrix.rooms.map(_toRoom).toList();

  @override
  Future<String?> getOrCreateRoom({
    required String userId,
    required String displayName,
    String? avatarUrl, // ✅ added
  }) async {
    throw UnimplementedError(
      'getOrCreateRoom: use RoomCreator.getOrCreateRoom() directly '
      'and pass the resulting roomId to the UI.',
    );
  }

  @override
  Future<void> markRoomAsRead(String roomId) async {
    try {
      final room = _matrix.client.getRoomById(roomId);
      final last = room?.lastEvent;
      if (last == null) return;
      await room!.setReadMarker(last.eventId, mRead: last.eventId);
      chatLog('[MatrixChatProvider] marked as read: $roomId');
    } catch (e) {
      chatLog('[MatrixChatProvider] markRoomAsRead error (non-fatal): $e');
    }
  }

  @override
  Stream<List<ChatRoom>> roomsStream() {
    final controller = StreamController<List<ChatRoom>>.broadcast();

    // Emit current state immediately
    controller.add(getRooms());

    // Re-emit on every sync
    _matrix.addSyncListener('roomsStream', () {
      if (!controller.isClosed) {
        controller.add(getRooms());
      }
    });

    controller.onCancel = () {
      _matrix.removeSyncListener('roomsStream');
    };

    return controller.stream;
  }

  // ── Messages ───────────────────────────────────────────

  @override
  Future<List<ChatMessage>> loadMessages(
    String roomId, {
    int limit = 20,
  }) async {
    final timeline = await _getOrOpenTimeline(roomId, limit: limit);
    if (timeline == null) return [];
    return _filteredMessages(timeline);
  }

  @override
  Future<void> loadMoreHistory(String roomId, {int limit = 20}) async {
    final timeline = _timelines[roomId];
    if (timeline == null) return;

    try {
      await timeline.getRoomEvents(
        direction: matrix.Direction.b,
        historyCount: limit,
        filter: matrix.StateFilter(types: [matrix.EventTypes.Message]),
      );
      // ✅ Single history fetch — removed the duplicate requestHistory call
      await timeline.requestHistory(
        historyCount: limit,
        filter: matrix.StateFilter(
          types: [matrix.EventTypes.Message],
          lazyLoadMembers: true,
        ),
      );

      // Push updated messages to stream
      _messageControllers[roomId]?.add(_filteredMessages(timeline));
      chatLog('[MatrixChatProvider] loadMoreHistory done for $roomId');
    } catch (e) {
      chatLog('[MatrixChatProvider] loadMoreHistory error: $e');
    }
  }
  // @override
  // Future<void> loadMoreHistory(String roomId, {int limit = 20}) async {
  //   final timeline = _timelines[roomId];
  //   if (timeline == null) return;

  //   try {
  //     await timeline.getRoomEvents(
  //       direction: matrix.Direction.b,
  //       historyCount: limfit,
  //       filter: matrix.StateFilter(types: [matrix.EventTypes.Message]),
  //     );
  //     await timeline.requestHistory(historyCount: limit);

  //     // Push updated messages to stream
  //     _messageControllers[roomId]?.add(_filteredMessages(timeline));
  //     chatLog('[MatrixChatProvider] loadMoreHistory done for $roomId');
  //   } catch (e) {
  //     chatLog('[MatrixChatProvider] loadMoreHistory error: $e');
  //   }
  // }

  @override
  Future<String?> sendText(
    String roomId,
    String text, {
    String? replyToId,
    String? editOfId,
  }) async {
    try {
      final room = _requireRoom(roomId);

      if (editOfId != null) {
        return room.sendTextEvent(text, editEventId: editOfId);
      }

      if (replyToId != null) {
        final timeline = _timelines[roomId];
        final replyEvent = timeline?.events.firstWhere(
          (e) => e.eventId == replyToId,
          orElse: () => timeline.events.first,
        );
        return room.sendTextEvent(text, inReplyTo: replyEvent);
      }

      return room.sendTextEvent(text);
    } catch (e) {
      chatLog('[MatrixChatProvider] sendText error: $e');
      return null;
    }
  }

  @override
  Future<String?> sendAudio(
    String roomId,
    String filePath, {
    String? replyToId, // ✅ added
  }) async {
    try {
      final room = _requireRoom(roomId);
      final bytes = await File(filePath).readAsBytes();
      final matrixFile = matrix.MatrixAudioFile(
        bytes: bytes,
        name: 'voice_message.m4a',
        mimeType: 'audio/m4a',
      );

      if (replyToId != null) {
        final timeline = _timelines[roomId];
        final replyEvent = timeline?.events.firstWhere(
          (e) => e.eventId == replyToId,
          orElse: () => timeline.events.first,
        );
        return room.sendFileEvent(matrixFile, inReplyTo: replyEvent);
      }

      return room.sendFileEvent(matrixFile);
    } catch (e) {
      chatLog('[MatrixChatProvider] sendAudio error: $e');
      return null;
    }
  }

  @override
  Future<String?> sendEdit(
    String roomId,
    String eventId,
    String newText,
  ) async {
    try {
      final room = _requireRoom(roomId);
      return room.sendTextEvent(newText, editEventId: eventId);
    } catch (e) {
      chatLog('[MatrixChatProvider] sendEdit error: $e');
      return null;
    }
  }

  @override
  Future<void> deleteMessage(String roomId, String eventId,
      {String? reason}) async {
    try {
      final room = _requireRoom(roomId);
      await room.redactEvent(eventId, reason: reason);
    } catch (e) {
      chatLog('[MatrixChatProvider] deleteMessage error: $e');
    }
  }

  // ── Realtime stream ────────────────────────────────────

  @override
  Stream<List<ChatMessage>> messagesStream(String roomId) {
    // Reuse existing controller if already streaming
    if (_messageControllers.containsKey(roomId)) {
      return _messageControllers[roomId]!.stream;
    }

    final controller = StreamController<List<ChatMessage>>.broadcast();
    _messageControllers[roomId] = controller;

    // Define the push function — used both for existing and new timelines
    void pushMessages() {
      final timeline = _timelines[roomId];
      if (timeline != null && !controller.isClosed) {
        controller.add(_filteredMessages(timeline));
      }
    }

    if (_timelines.containsKey(roomId)) {
      // Timeline already opened by loadMessages() — re-open it with onUpdate
      // so new messages are pushed to the stream.
      final room = _matrix.client.getRoomById(roomId);
      if (room != null) {
        // Cancel old timeline and reopen with onUpdate wired to pushMessages
        _timelines[roomId]?.cancelSubscriptions();
        _timelines.remove(roomId);

        room.getTimeline(onUpdate: pushMessages).then((timeline) {
          _timelines[roomId] = timeline;
          // Emit current messages immediately
          if (!controller.isClosed) {
            controller.add(_filteredMessages(timeline));
          }
        });
      } else {
        // Room not found but timeline cached — just emit what we have
        pushMessages();
      }
    } else {
      // No timeline yet — open fresh with onUpdate wired up
      _getOrOpenTimeline(roomId, onUpdate: pushMessages).then((timeline) {
        if (timeline != null && !controller.isClosed) {
          controller.add(_filteredMessages(timeline));
        }
      });
    }

    controller.onCancel = () {
      _timelines[roomId]?.cancelSubscriptions();
      _timelines.remove(roomId);
      _messageControllers.remove(roomId);
    };

    return controller.stream;
  }
  // ── Private helpers ────────────────────────────────────

  Future<matrix.Timeline?> _getOrOpenTimeline(
    String roomId, {
    int limit = 20,
    void Function()? onUpdate,
  }) async {
    if (_timelines.containsKey(roomId)) return _timelines[roomId];

    try {
      final room = _matrix.client.getRoomById(roomId);
      if (room == null) {
        chatLog('[MatrixChatProvider] room not found: $roomId');
        return null;
      }

      final timeline = await room.getTimeline(
        onUpdate: onUpdate ?? () {},
      );
      await timeline.getRoomEvents(
        direction: matrix.Direction.b,
        historyCount: limit,
        filter: matrix.StateFilter(types: [matrix.EventTypes.Message]),
      );
      await timeline.requestHistory(
        historyCount: limit,
        filter: matrix.StateFilter(
            types: [matrix.EventTypes.Message], lazyLoadMembers: true),
      );
      // Initial history load
      // await timeline.getRoomEvents(
      //   direction: matrix.Direction.b,
      //   historyCount: limit,
      //   filter: matrix.StateFilter(types: [matrix.EventTypes.Message]),
      // );
      await timeline.requestHistory(
          historyCount: limit,
          filter: matrix.StateFilter(types: [matrix.EventTypes.Message]));

      _timelines[roomId] = timeline;
      chatLog('[MatrixChatProvider] timeline opened for $roomId');
      return timeline;
    } catch (e) {
      chatLog('[MatrixChatProvider] _getOrOpenTimeline error: $e');
      return null;
    }
  }

  matrix.Room _requireRoom(String roomId) {
    final room = _matrix.client.getRoomById(roomId);
    if (room == null) throw StateError('Room not found: $roomId');
    return room;
  }

  @override
  Future<void> logout() async {
    chatLog('[MatrixChatProvider] logout started');

    // 1. Cancel timelines
    for (final t in _timelines.values) {
      t.cancelSubscriptions();
    }
    _timelines.clear();

    // 2. Close stream controllers
    for (final c in _messageControllers.values) {
      await c.close();
    }
    _messageControllers.clear();

    // 3. Reset ChatSession flags
    ChatSession.reset();

    // 4. Full Matrix + auth + token wipe
    await ZtChat.logout();

    chatLog('[MatrixChatProvider] logout complete');
  }
}
