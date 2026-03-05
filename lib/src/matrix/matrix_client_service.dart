import 'dart:async';

import 'package:matrix/matrix.dart';
import 'package:zt_lib_chat/src/auth/auth_service.dart';
import 'package:zt_lib_chat/src/internal/logging.dart';
import 'package:zt_lib_chat/src/matrix/matrix_initializer.dart';
import 'package:zt_lib_chat/src/models/room_summary.dart';

/// Singleton that owns the Matrix [Client] instance for the lifetime
/// of the app session.
///
/// ## Lifecycle
/// ```
/// init()          → probe token → boot → sync → ready
/// reset()         → dispose client → clear state → back to uninitialized
/// ```
///
/// ## Usage
/// ```dart
/// final matrix = MatrixClientService();   // same instance everywhere
/// final ok = await matrix.init();
/// if (ok) {
///   final rooms = matrix.rooms;
/// }
/// ```
class MatrixClientService {
  // ── Singleton ────────────────────────────────────────────────────────────────

  static final MatrixClientService _instance = MatrixClientService._internal();
  factory MatrixClientService() => _instance;
  MatrixClientService._internal();

  // ── State ────────────────────────────────────────────────────────────────────

  Client? _client;
  bool _initialized = false;
  bool _initInFlight = false;

  StreamSubscription<SyncUpdate>? _syncSub;
 StreamSubscription<Event>? _timelineSub;

  /// Callbacks registered by Riverpod notifiers to react to sync updates.
  /// Key = an arbitrary label, value = the callback.
  final Map<String, VoidCallback> _onSyncListeners = {};
  final Map<String, RoomEventCallback> _onEventListeners = {};

  // ── Public getters ───────────────────────────────────────────────────────────

  bool get isInitialized => _initialized;

  /// The underlying Matrix [Client].
  /// Throws if [init] has not completed successfully.
  Client get client {
    assert(_initialized && _client != null,
        'MatrixClientService: call init() before accessing client');
    return _client!;
  }

  /// All joined rooms, sorted by most-recent activity first.
  List<Room> get rooms {
    if (!_initialized || _client == null) return [];
    return [..._client!.rooms]..sort((a, b) {
        final aTs = a.lastEvent?.originServerTs ?? DateTime(0);
        final bTs = b.lastEvent?.originServerTs ?? DateTime(0);
        return bTs.compareTo(aTs);
      });
  }

  /// Find a room by its Matrix room ID.
  Room? roomById(String roomId) => _client?.getRoomById(roomId);

  // ── Init ─────────────────────────────────────────────────────────────────────

  /// Boot the Matrix client.
  ///
  /// Safe to call multiple times — returns immediately if already initialized.
  /// Returns `false` if credentials are missing or boot fails.

Future<bool> init() async {
    if (_initialized) return true;

    // ✅ Guard: reset stale _initInFlight in case of a previous crashed init
    if (_initInFlight) {
      chatLog('[MatrixClientService] init already in flight — waiting');
      int waited = 0;
      while (_initInFlight && waited < 50) {
        await Future.delayed(const Duration(milliseconds: 50));
        waited++;
      }
      // If still in flight after 2.5s, reset and retry
      if (_initInFlight) {
        chatLog('[MatrixClientService] init stuck — resetting flight flag');
        _initInFlight = false;
      }
      if (_initialized) return true;
    }

    _initInFlight = true;
    chatLog('[MatrixClientService] init started');

    try {
      // 1️⃣ Load stored session
      final session = await MatrixInitializer.loadSession();
      if (MatrixInitializer.isSessionIncomplete(session)) {
        chatLog('[MatrixClientService] session incomplete — cannot init');
        return false;
      }

      // 2️⃣ Probe token validity
      try {
        await MatrixInitializer.probeWhoAmI(
          homeserver: session.homeserver!,
          accessToken: session.accessToken!,
        );
      } on MatrixInitException catch (e) {
        if (e.isRecoverableByRelogin) {
          chatLog('[MatrixClientService] token invalid → reloginWithNewDevice');
          final ok = await AuthService.reloginWithNewDevice();
          if (!ok) {
            chatLog('[MatrixClientService] relogin failed');
            return false;
          }
          // Credentials updated — fall through to boot with new token
        } else {
          chatLog('[MatrixClientService] non-recoverable init error: $e');
          return false;
        }
      }

      // 3️⃣ Boot
      return await _boot();
    } catch (e, st) {
      chatLog('[MatrixClientService] unexpected init error: $e\n$st');
      await reset();
      return false;
    } finally {
      _initInFlight = false;
    }
  }

// ── Reset ─────────────────────────────────────────────────────────────────────

  Future<void> reset() async {
    chatLog('[MatrixClientService] reset started');

    // ✅ Reset flight flag so next init() doesn't get stuck
    _initInFlight = false;

    await _syncSub?.cancel();
    await _timelineSub?.cancel();
    _syncSub = null;
    _timelineSub = null;

    _onSyncListeners.clear();
    _onEventListeners.clear();

    try {
      await _client?.dispose();
    } catch (e) {
      chatLog('[MatrixClientService] dispose error (ignored): $e');
    }

    _client = null;
    _initialized = false;

    chatLog('[MatrixClientService] reset complete');
  }

Future<bool> _boot() async {
    final session = await MatrixInitializer.loadSession();

    try {
      _client = await MatrixInitializer.createClient(session);
    } catch (e) {
      chatLog('[MatrixClientService] createClient failed: $e');
      return false;
    }

    try {
      await _client!.database?.clear();
    } catch (e) {
      chatLog('[MatrixClientService] database clear error: $e');
    }

    // ✅ 1. Sync to get room list
   // await _primeSync();

    // ✅ 2. Join pending invites
    await MatrixInitializer.autoJoinInvites(_client!);

    // ✅ 3. Sync again after joining
    await _primeSync();

    // ✅ 4. Pre-load all room timelines so latest messages are cached
  //  await _bootstrapRooms();

    _startSync();
    _startEventListeners();

    _initialized = true;
    chatLog(
        '[MatrixClientService] boot complete rooms=${_client!.rooms.length}');
    _notifySyncListeners();
    return true;
  } // ── Sync ─────────────────────────────────────────────────────────────────────

  /// One-shot sync to prime the initial room/event state before
  /// starting the continuous loop.
  ///
  /// Skipped if the client is not fully ready — the continuous sync
  /// loop will handle the first sync instead.
  Future<void> _primeSync() async {
    // Guard: accessToken must be set or the SDK will crash in defineFilter
    if (_client!.accessToken == null || _client!.accessToken!.isEmpty) {
      chatLog(
          '[MatrixClientService] primeSync skipped — accessToken not ready');
      return;
    }
    try {
      chatLog('[MatrixClientService] priming sync…');
      await _client!.oneShotSync();
      chatLog('[MatrixClientService] prime sync done');
    } catch (e) {
      // Non-fatal — continuous sync will catch up
      chatLog('[MatrixClientService] prime sync failed (non-fatal): $e');
    }
  }

  /// Start the continuous /sync loop.
  void _startSync() {
    _syncSub?.cancel();
    _syncSub = _client!.onSync.stream.listen(
      (_) => _notifySyncListeners(),
      onError: (e) => chatLog('[MatrixClientService] sync stream error: $e'),
    );

    // Kick off the sync loop.
    // Use unawaited + try/catch instead of catchError — catchError requires
    // the handler to return the same type as the Future, which causes an
    // "Invalid argument(s) (onError)" crash at runtime.
    _runSyncLoop();

    chatLog('[MatrixClientService] sync loop started');
  }

  Future<void> _runSyncLoop() async {
    try {
      await _client!.sync();
    } catch (e) {
      chatLog('[MatrixClientService] sync loop error: $e');
    }
  }

  // ── Event listeners ──────────────────────────────────────────────────────────
void _startEventListeners() {
    _timelineSub?.cancel();

    // ✅ Use onTimelineEvent instead of deprecated onEvent
    _timelineSub = _client!.onTimelineEvent.stream.listen(
      (event) {
        chatLog('[MatrixClientService] timeline event '
            'type=${event.type} room=${event.roomId}');

        for (final cb in _onEventListeners.values) {
          cb(event);
        }

        _notifySyncListeners();
      },
      onError: (e) => chatLog('[MatrixClientService] timeline error: $e'),
    );

    chatLog('[MatrixClientService] event listeners started');
  }
  // ── Listener registration (used by Riverpod notifiers) ───────────────────────

  /// Register a callback that fires after every /sync response.
  /// [label] is used to identify the listener for removal.
  void addSyncListener(String label, VoidCallback callback) {
    _onSyncListeners[label] = callback;
    chatLog('[MatrixClientService] sync listener added: $label');
  }

  void removeSyncListener(String label) {
    _onSyncListeners.remove(label);
    chatLog('[MatrixClientService] sync listener removed: $label');
  }

  /// Register a callback that fires on every incoming timeline event.
  void addEventListener(String label, RoomEventCallback callback) {
    _onEventListeners[label] = callback;
    chatLog('[MatrixClientService] event listener added: $label');
  }

  void removeEventListener(String label) {
    _onEventListeners.remove(label);
  }

  void _notifySyncListeners() {
    for (final cb in _onSyncListeners.values) {
      cb();
    }
  }

  // ── Room operations ───────────────────────────────────────────────────────────

  /// Send a text message to [roomId].
  Future<String?> sendTextMessage({
    required String roomId,
    required String body,
  }) async {
    final room = _requireRoom(roomId);
    return room.sendTextEvent(body);
  }

  /// Send an edit for an existing event.
  Future<String?> sendEdit({
    required String roomId,
    required String targetEventId,
    required String newBody,
  }) async {
    final room = _requireRoom(roomId);
    return room.sendEvent(
      {
        'msgtype': MessageTypes.Text,
        'body': '* $newBody',
        'm.new_content': {'msgtype': MessageTypes.Text, 'body': newBody},
        'm.relates_to': {
          'rel_type': 'm.replace',
          'event_id': targetEventId,
        },
      },
      type: EventTypes.Message,
      txid: _txnId('edit'),
    );
  }
/// Pre-load all room timelines at boot so latest messages are ready.
  Future<void> _bootstrapRooms() async {
    final joined =
        _client!.rooms.where((r) => r.membership == Membership.join).toList();

    chatLog('[MatrixClientService] bootstrapping ${joined.length} rooms');

    for (final room in joined) {
      try {
        final timeline = await room.getTimeline();
        await timeline.getRoomEvents(
          direction: Direction.b,
          historyCount: 30,
          filter: StateFilter(
            types: [EventTypes.Message],
          ),
        );
        timeline.cancelSubscriptions();
      } catch (e) {
        chatLog('[MatrixClientService] bootstrap error for ${room.id}: $e');
      }
    }
  }
  /// Redact (delete) an event.
  Future<String?> redactEvent({
    required String roomId,
    required String eventId,
    String? reason,
  }) async {
    final room = _requireRoom(roomId);
    return room.redactEvent(
      eventId,
      reason: reason,
      txid: _txnId('redact'),
    );
  }

  /// Invite a user to a room.
  Future<void> inviteUser({
    required String roomId,
    required String userId,
  }) async {
    final room = _requireRoom(roomId);
    await room.invite(userId);
  }

  /// Kick a user from a room.
  Future<void> kickUser({
    required String roomId,
    required String userId,
    String? reason,
  }) async {
    final room = _requireRoom(roomId);
    await room.kick(userId); // matrix SDK kick() has no reason param
  }

  // ── Room summaries ────────────────────────────────────────────────────────────

  /// Convert the current room list to lightweight [RoomSummary] models.
  /// Called by the Riverpod notifier — no Matrix types leak to the UI layer.
  List<ChatRoomSummary> getRoomSummaries() {
    final summaries = rooms.map(ChatRoomSummary.fromRoom).toList();
    // Kick off async member fetches for DM rooms whose display name looks
    // like a raw Matrix ID — this resolves names on the next sync tick.
    _fetchMissingMemberProfiles();
    return summaries;
  }

  /// For each direct room, resolve display name from [ContactAvatarCache].
  ///
  /// We do NOT fetch profiles from the homeserver — the other user may not
  /// have called /matrix/ensure yet, causing M_UNKNOWN: No row found errors.
  /// The cache is populated from the host app's contact list and is the
  /// only reliable source of names/avatars for DM rooms.
  void _fetchMissingMemberProfiles() {
    // No-op: profile fetching removed — always returns M_UNKNOWN for users
    // who haven't completed Matrix registration on the homeserver.
    // Names and avatars are resolved via ContactAvatarCache instead.
  }

  // ── Reset ─────────────────────────────────────────────────────────────────────

 
  // ── Private utils ─────────────────────────────────────────────────────────────

  Room _requireRoom(String roomId) {
    final room = _client?.getRoomById(roomId);
    if (room == null) throw StateError('Room not found: $roomId');
    return room;
  }

  String _txnId(String kind) =>
      '${kind}_${DateTime.now().microsecondsSinceEpoch}';
}

// ── Type aliases ──────────────────────────────────────────────────────────────

typedef VoidCallback = void Function();
typedef RoomEventCallback = void Function(Event event); // matrix.Event
