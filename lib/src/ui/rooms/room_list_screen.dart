import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get_it/get_it.dart';
import 'package:zt_lib_chat/src/chat/abstractions/chat_room.dart';
import 'package:zt_lib_chat/src/chat/presentation/screens/contact_list_screen.dart';
import 'package:zt_lib_chat/src/chat/providers/chat_provider_interface.dart';
import 'package:zt_lib_chat/src/providers/chat_session_provider.dart';
import 'package:zt_lib_chat/src/providers/chat_session_state.dart';
import 'package:zt_lib_chat/src/ui/rooms/room_list_tile.dart';

/// The conversations list screen.
///
/// Handles all three states automatically:
/// - Session not ready → loading / error UI
/// - No rooms          → empty state
/// - Rooms loaded      → scrollable list, pull-to-refresh
///
/// ## Minimal usage
/// ```dart
/// Navigator.push(context, MaterialPageRoute(
///   builder: (_) => const RoomListScreen(),
/// ));
/// ```
///
/// ## With custom callbacks
/// ```dart
/// RoomListScreen(
///   onRoomTap: (room) => context.push('/chat/${room.id}'),
///   onNewRoom: (roomId) => context.push('/chat/$roomId'),
///   appBarTitle: 'Messages',
/// )
/// ```
class RoomListScreen extends ConsumerStatefulWidget {
  /// Called when a room tile is tapped.
  final void Function(ChatRoom room)? onRoomTap;

  /// Called when a room tile is long-pressed.
  final void Function(ChatRoom room)? onRoomLongPress;

  /// Called when a new or existing DM room is ready after tapping a contact.
  /// If null, the compose FAB is hidden.
  final void Function(String roomId)? onNewRoom;

  /// Custom app bar title. Defaults to 'Messages'.
  final String appBarTitle;

  /// Extra actions in the app bar (e.g. search).
  final List<Widget>? appBarActions;

  /// Widget shown when the room list is empty.
  final Widget? emptyStateWidget;

  /// Widget builder for each room tile.
  final Widget Function(ChatRoom room)? tileBuilder;

  const RoomListScreen({
    super.key,
    this.onRoomTap,
    this.onRoomLongPress,
    this.onNewRoom,
    this.appBarTitle = 'Messages',
    this.appBarActions,
    this.emptyStateWidget,
    this.tileBuilder,
  });

  @override
  ConsumerState<RoomListScreen> createState() => _RoomListScreenState();
}

class _RoomListScreenState extends ConsumerState<RoomListScreen> {
  late final ChatProviderInterface _chat;
  List<ChatRoom> _rooms = [];
  bool _loadingRooms = true;

  @override
  void initState() {
    super.initState();
    _chat = GetIt.I<ChatProviderInterface>();
    // Seed with current snapshot immediately, then stream live updates
    _rooms = _chat.getRooms();
    _loadingRooms = _rooms.isEmpty;

    _chat.roomsStream().listen((rooms) {
      if (!mounted) return;
      setState(() {
        _rooms = rooms;
        _loadingRooms = false;
      });
    });
  }

  void _openContactList(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ContactListScreen(
          onRoomReady: (roomId) {
            Navigator.pop(context);
            widget.onNewRoom?.call(roomId);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(chatSessionProvider);

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openContactList(context),
        child: const Icon(Icons.edit_outlined),
      ),
      body: _buildBody(context, session),
    );
  }

  Widget _buildBody(BuildContext context, ChatSessionState session) {
    // ── Session initializing ───────────────────────────────────────────────
    if (session.isInitializing) {
      return const _LoadingView(message: 'Connecting to chat…');
    }

    // ── Session error ──────────────────────────────────────────────────────
    if (session.hasError) {
      return _ErrorView(
        error: session.error,
        onRetry: () => ref.read(chatSessionProvider.notifier).retry(),
      );
    }

    // ── Rooms loading ──────────────────────────────────────────────────────
    if (_loadingRooms) {
      return const _LoadingView(message: 'Loading conversations…');
    }

    // ── Empty state ────────────────────────────────────────────────────────
    if (_rooms.isEmpty) {
      return widget.emptyStateWidget ?? const _EmptyView();
    }

    // ── Room list ──────────────────────────────────────────────────────────
    return RefreshIndicator(
      onRefresh: () async {
        final rooms = _chat.getRooms();
        if (mounted) setState(() => _rooms = rooms);
      },
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: _rooms.length,
        separatorBuilder: (_, __) => const Divider(
          height: 1,
          indent: 72,
          endIndent: 0,
        ),
        itemBuilder: (context, index) {
          final room = _rooms[index];
          return widget.tileBuilder?.call(room) ??
              RoomListTile(
                room: room,
                onTap: () => widget.onRoomTap?.call(room),
                onLongPress: () => widget.onRoomLongPress?.call(room),
              );
        },
      ),
    );
  }
}

// ── Sub-widgets ───────────────────────────────────────────────────────────────

class _LoadingView extends StatelessWidget {
  final String message;
  const _LoadingView({required this.message});

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator.adaptive(),
            const SizedBox(height: 16),
            Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      );
}

class _ErrorView extends StatelessWidget {
  final Object? error;
  final VoidCallback onRetry;

  const _ErrorView({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: 48,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 16),
              Text(
                'Could not load messages',
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                error?.toString() ?? 'Unknown error',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 24),
              FilledButton.tonal(
                onPressed: onRetry,
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
}

class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.chat_bubble_outline_rounded,
              size: 64,
              color: Theme.of(context)
                  .colorScheme
                  .onSurfaceVariant
                  .withOpacity(0.4),
            ),
            const SizedBox(height: 16),
            Text(
              'No conversations yet',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'Your messages will appear here',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurfaceVariant
                        .withOpacity(0.6),
                  ),
            ),
          ],
        ),
      );
}
