import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zt_lib_chat/src/chat/data/contacts_repository_impl.dart';
import 'package:zt_lib_chat/src/chat/usecases/fetch_contacts_usecase.dart' show FetchContactsUseCase;
import 'package:zt_lib_chat/src/internal/logging.dart';
import 'package:zt_lib_chat/src/matrix/contact_avatar_cache.dart';
import 'package:zt_lib_chat/src/matrix/matrix_client_service.dart';
import 'package:zt_lib_chat/src/models/room_summary.dart';
import 'package:zt_lib_chat/src/providers/chat_session_provider.dart';

// ── State ─────────────────────────────────────────────────────────────────────

class RoomListState {
  final List<ChatRoomSummary> rooms;
  final bool isLoading;
  final Object? error;

  const RoomListState({
    this.rooms = const [],
    this.isLoading = false,
    this.error = null,
  });

  bool get isEmpty => rooms.isEmpty && !isLoading;
  bool get hasError => error != null;

  RoomListState copyWith({
    List<ChatRoomSummary>? rooms,
    bool? isLoading,
    Object? error,
  }) =>
      RoomListState(
        rooms: rooms ?? this.rooms,
        isLoading: isLoading ?? this.isLoading,
        error: error ?? this.error,
      );
}

// ── Notifier ──────────────────────────────────────────────────────────────────

/// Keeps the room list in sync with the Matrix client.
///
/// Registers as a sync listener on [MatrixClientService] — every /sync
/// response triggers a room list refresh and Riverpod rebuilds watchers.
///
/// ```dart
/// final roomList = ref.watch(roomListProvider);
///
/// if (roomList.isLoading) return CircularProgressIndicator();
/// if (roomList.hasError)  return ErrorWidget(roomList.error);
///
/// return ListView(
///   children: roomList.rooms.map((r) => RoomTile(r)).toList(),
/// );
/// ```
class RoomListNotifier extends StateNotifier<RoomListState> {
  final Ref _ref;
  static const _listenerLabel = 'roomListNotifier';

  bool _syncListenerRegistered = false;

  RoomListNotifier(this._ref) : super(const RoomListState(isLoading: true)) {
    _init();
  }

  void _init() {
    // Listen to session changes — no explicit type arg, Dart infers it
    _ref.listen(
      chatSessionProvider,
      (previous, next) {
        if (next.isReady && !(previous?.isReady ?? false)) {
          _onSessionReady();
        }
        if (next.hasError) {
          state = RoomListState(error: next.error, isLoading: false);
        }
      },
      fireImmediately: true,
    );
  }
void _onSessionReady() {
    if (_syncListenerRegistered) return;
    _syncListenerRegistered = true;

    chatLog('[RoomListNotifier] session ready — loading rooms');

    // Warm avatar cache before first room load
    _warmAvatarCache();

    _loadRooms();
    MatrixClientService().addSyncListener(_listenerLabel, _loadRooms);
  }

  Future<void> _warmAvatarCache() async {
    try {
      final config = _ref.read(ztChatConfigProvider);
      final repo = ContactsRepositoryImpl(dio: config.dioClient.dio);
      final contacts = await FetchContactsUseCase(repo).execute();

      final env = config.environmentConfig.environment.name;
      final serverName = config.environmentConfig.serverName;

      for (final contact in contacts) {
        if (contact.userId == null || contact.userId!.isEmpty) continue;
        if (contact.picture == null || contact.picture!.isEmpty) continue;
        final matrixUserId = '@$env-${contact.userId}:$serverName';
        ContactAvatarCache.instance.store(matrixUserId, contact.picture);
      }

      chatLog(
          '[RoomListNotifier] avatar cache warmed for ${contacts.length} contacts');

      // Reload rooms now that cache is populated
      _loadRooms();
    } catch (e) {
      chatLog('[RoomListNotifier] avatar cache warm failed: $e');
    }
  }
  void _loadRooms() {
    try {
      final summaries = MatrixClientService().getRoomSummaries();

      // Skip rebuild if list hasn't changed
      if (_listsEqual(state.rooms, summaries)) return;

      state = RoomListState(rooms: summaries, isLoading: false);
      chatLog('[RoomListNotifier] rooms updated count=${summaries.length}');
    } catch (e) {
      chatLog('[RoomListNotifier] error loading rooms: $e');
      state = RoomListState(error: e, isLoading: false);
    }
  }

  /// Refresh rooms on demand (e.g. pull-to-refresh).
  void refresh() => _loadRooms();

  bool _listsEqual(List<ChatRoomSummary> a, List<ChatRoomSummary> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  void dispose() {
    MatrixClientService().removeSyncListener(_listenerLabel);
    super.dispose();
  }
}

// ── Provider ──────────────────────────────────────────────────────────────────

/// Reactive room list provider.
///
/// Rebuilds automatically after every Matrix /sync response.
final roomListProvider = StateNotifierProvider<RoomListNotifier, RoomListState>(
  (ref) => RoomListNotifier(ref),
);
/// Total unread messages across all rooms
final totalUnreadProvider = Provider<int>((ref) {
  final roomList = ref.watch(roomListProvider);
  return roomList.rooms.fold(0, (sum, room) => sum + room.unreadCount);
});
