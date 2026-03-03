import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zt_lib_chat/src/chat/domain/chat_contact.dart';
import 'package:zt_lib_chat/src/chat/presentation/providers/contact_list_provider.dart';
import 'package:zt_lib_chat/src/config/zt_chat_config.dart';
import 'package:zt_lib_chat/src/internal/logging.dart';
import 'package:zt_lib_chat/src/matrix/room_creator.dart';
import 'package:zt_lib_chat/src/models/chat_contact.dart';
import 'package:zt_lib_chat/src/models/room_summary.dart';
import 'package:zt_lib_chat/src/ui/chat/chat_room_screen.dart';
import 'package:zt_lib_chat/zt_lib_chat.dart';

/// Screen that lists all contacts (travellers + guides).
/// Tapping a contact opens or creates a DM room.
///
/// ## Usage
/// ```dart
/// ContactListScreen(
///   onRoomReady: (roomId) => context.push('/chat/$roomId'),
/// )
/// ```
class ContactListScreen extends ConsumerStatefulWidget {
  /// Called when a room is ready (created or existing).
  /// The host app handles navigation.
  final void Function(String roomId)? onRoomReady;

  /// Custom app bar title.
  final String appBarTitle;

  const ContactListScreen({
    super.key,
    this.onRoomReady,
    this.appBarTitle = 'New Conversation',
  });

  @override
  ConsumerState<ContactListScreen> createState() => _ContactListScreenState();
}

class _ContactListScreenState extends ConsumerState<ContactListScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  String? _loadingContactId; // shows spinner on tapped contact

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _onContactTap(ChatContact contact) async {
    if (_loadingContactId != null) return; // prevent double tap

    setState(() => _loadingContactId = contact.id);

    try {
      final config = ref.read(ztChatConfigProvider);
      final env = config.environmentConfig.environment.name; // 'staging'
      final serverName = config.environmentConfig.serverName;
      final chatManagerBaseUrl = config.environmentConfig.chatManagerBaseUrl;
 
      final roomId = await RoomCreator.getOrCreateRoom(
        contact: contact,
        environment: env,
        serverName: serverName,
      );

      if (roomId != null) {
     if (widget.onRoomReady != null) {
          widget.onRoomReady!(roomId); // host app handles it
        } else {
          // lib handles it internally
          Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ChatRoomScreen(roomId: roomId),
              ));
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not open conversation')),
          );
        }
      }
    } on RoomCreationException catch (e) {
      chatLog('[ContactListScreen] room creation error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } catch (e) {
      chatLog('[ContactListScreen] error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingContactId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(contactListProvider);
    final contacts = _query.isEmpty
        ? state.contacts
        : ref.read(contactListProvider.notifier).search(_query);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.appBarTitle,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search contacts…',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Theme.of(context)
                    .colorScheme
                    .surfaceVariant
                    .withOpacity(0.5),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: EdgeInsets.zero,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
        ),
      ),
      body: _buildBody(context, state, contacts),
    );
  }

  Widget _buildBody(
    BuildContext context,
    ContactListState state,
    List<ChatContact> contacts,
  ) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator.adaptive());
    }

    if (state.hasError) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline,
                size: 48, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 16),
            Text('Could not load contacts',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            FilledButton.tonal(
              onPressed: () => ref.read(contactListProvider.notifier).refresh(),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (contacts.isEmpty) {
      return Center(
        child: Text(
          _query.isEmpty ? 'No contacts found' : 'No results for "$_query"',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(contactListProvider.notifier).refresh(),
      child: ListView.separated(
        itemCount: contacts.length,
        separatorBuilder: (_, __) =>
            const Divider(height: 1, indent: 72, endIndent: 0),
        itemBuilder: (context, index) {
          final contact = contacts[index];
          final isLoading = _loadingContactId == contact.id;

          return ListTile(
            leading: _Avatar(contact: contact),
            title: Text(
              contact.fullName,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            subtitle: contact.email != null
                ? Text(
                    contact.email!,
                    style: Theme.of(context).textTheme.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  )
                : null,
            trailing: isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator.adaptive(strokeWidth: 2),
                  )
                : Icon(
                    Icons.chevron_right,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            onTap: isLoading ? null : () => _onContactTap(contact),
          );
        },
      ),
    );
  }
}

// ── Avatar ────────────────────────────────────────────────────────────────────

class _Avatar extends StatelessWidget {
  final ChatContact contact;
  const _Avatar({required this.contact});

  @override
  Widget build(BuildContext context) {
    final picture = contact.picture;
    final initials = contact.fullName
        .trim()
        .split(' ')
        .where((s) => s.isNotEmpty)
        .take(2)
        .map((s) => s[0].toUpperCase())
        .join();

    return CircleAvatar(
      radius: 24,
      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      backgroundImage:
          picture != null && picture.isNotEmpty ? NetworkImage(picture) : null,
      child: picture == null || picture.isEmpty
          ? Text(
              initials,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            )
          : null,
    );
  }
}
