import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zt_lib_chat/src/chat/domain/chat_contact.dart';
import 'package:zt_lib_chat/src/chat/presentation/providers/contact_list_provider.dart';
import 'package:zt_lib_chat/src/config/zt_chat_config.dart';
import 'package:zt_lib_chat/src/internal/logging.dart';
import 'package:zt_lib_chat/src/matrix/room_creator.dart';
import 'package:zt_lib_chat/src/ui/chat/chat_room_screen.dart';
import 'package:zt_lib_chat/zt_lib_chat.dart';
import 'package:go_router/go_router.dart';
import 'package:zt_ui/zt_ui.dart';
import 'package:flutter_i18n/flutter_i18n.dart';

enum ContactFilter { all, guides, travellers }

class ContactListScreen extends ConsumerStatefulWidget {
  final void Function(String roomId)? onRoomReady;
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
  String? _loadingContactId;
  ContactFilter _filter = ContactFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
Future<void> _onContactTap(ChatContact contact) async {
    if (_loadingContactId != null) return;

    setState(() => _loadingContactId = contact.id);

    try {
      final config = ref.read(ztChatConfigProvider);

      final roomId = await RoomCreator.getOrCreateRoom(
        contact: contact,
        environment: config.environmentConfig.environment.name,
        serverName: config.environmentConfig.serverName,
      );

      if (roomId != null) {
        if (widget.onRoomReady != null) {
          widget.onRoomReady!(roomId);
        }
        if (mounted) {
          context.push(
            '/chat/room/$roomId',
            extra: {
              'roomName': contact.fullName, // ✅ from ChatContact
              'roomAvatar': contact.picture, // ✅ from ChatContact
            },
          );
        }
      } else {
        _showError('Could not open conversation');
      }
    } on RoomCreationException catch (e) {
      chatLog('[ContactListScreen] room creation error: $e');
      _showError(e.message);
    } catch (e) {
      chatLog('[ContactListScreen] error: $e');
      _showError('Error: $e');
    } finally {
      if (mounted) setState(() => _loadingContactId = null);
    }
  }
  void _showError(String message) {
    if (!mounted) return;

    ZtToast.show(
      context: context,
      message: FlutterI18n.translate(context, "Error"),
      type: ZtToastType.warning,
      duration: const Duration(seconds: 4),
      actionLabel: FlutterI18n.translate(context, "connection.dismiss"),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(contactListProvider);

    final contacts = _applyFilters(state.contacts);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.appBarTitle,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(110),
          child: Column(
            children: [
              /// 🔎 Search Field
              Padding(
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
                        .withOpacity(0.4),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: EdgeInsets.zero,
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),

              /// 🎯 Segmented Filter
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedButton<ContactFilter>(
                  segments: const [
                    ButtonSegment(
                      value: ContactFilter.all,
                      label: Text('All'),
                    ),
                    ButtonSegment(
                      value: ContactFilter.guides,
                      label: Text('Guides'),
                    ),
                    ButtonSegment(
                      value: ContactFilter.travellers,
                      label: Text('Travellers'),
                    ),
                  ],
                  selected: {_filter},
                  onSelectionChanged: (value) {
                    setState(() {
                      _filter = value.first;
                    });
                  },
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
      body: _buildBody(context, state, contacts),
    );
  }

  List<ChatContact> _applyFilters(List<ChatContact> contacts) {
    var filtered = contacts;

    /// Role filter (using enum)
    switch (_filter) {
      case ContactFilter.guides:
        filtered =
            filtered.where((c) => c.kind == ChatContactKind.guide).toList();
        break;

      case ContactFilter.travellers:
        filtered =
            filtered.where((c) => c.kind == ChatContactKind.traveller).toList();
        break;

      case ContactFilter.all:
        break;
    }

    /// Search filter (inside selected segment)
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();

      filtered = filtered.where((c) {
        return c.fullName.toLowerCase().contains(q) ||
            (c.email?.toLowerCase().contains(q) ?? false) ||
            (c.code?.toLowerCase().contains(q) ?? false);
      }).toList();
    }

    return filtered;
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
            const Text('Could not load contacts'),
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
        separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
        itemBuilder: (context, index) {
          final contact = contacts[index];
          final isLoading = _loadingContactId == contact.id;

          return ListTile(
            leading: _Avatar(contact: contact),
            title: Text(
              contact.fullName,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            subtitle: _RoleBadge(
                role: contact.kind == ChatContactKind.guide
                    ? 'guide'
                    : 'traveller'),
            trailing: isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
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

class _RoleBadge extends StatelessWidget {
  final String role;

  const _RoleBadge({required this.role});

  @override
  Widget build(BuildContext context) {
    final isGuide = role == 'guide';

    final bgColor =
        isGuide ? Colors.blue.withOpacity(0.1) : Colors.green.withOpacity(0.1);

    final textColor = isGuide ? Colors.blue : Colors.green;

    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        isGuide ? 'Guide' : 'Traveller',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
      ),
    );
  }
}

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
