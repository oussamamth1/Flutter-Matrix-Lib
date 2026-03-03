import 'package:flutter/material.dart';
import 'package:zt_lib_chat/src/chat/domain/chat_contact.dart';

/// A single contact row in the contact list.
class ContactTile extends StatelessWidget {
  final ChatContact contact;
  final bool isLoading;
  final VoidCallback? onTap;

  const ContactTile({
    super.key,
    required this.contact,
    this.isLoading = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: _ContactAvatar(contact: contact),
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
          : _KindBadge(kind: contact.kind),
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
      onTap: isLoading ? null : onTap,
    );
  }
}

// ── Avatar ────────────────────────────────────────────────────────────────────

class _ContactAvatar extends StatelessWidget {
  final ChatContact contact;
  const _ContactAvatar({required this.contact});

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

// ── Kind badge ────────────────────────────────────────────────────────────────

class _KindBadge extends StatelessWidget {
  final ChatContactKind kind;
  const _KindBadge({required this.kind});

  @override
  Widget build(BuildContext context) {
    if (kind == ChatContactKind.unknown) return const SizedBox.shrink();

    final label = kind == ChatContactKind.guide ? 'Guide' : 'Traveller';
    final color = kind == ChatContactKind.guide
        ? Colors.blue.shade700
        : Colors.green.shade700;

    return Text(
      label,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color),
    );
  }
}
