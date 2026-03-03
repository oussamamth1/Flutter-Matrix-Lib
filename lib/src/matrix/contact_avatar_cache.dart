// /// In-memory cache mapping Matrix userIds to contact picture URLs.
// ///
// /// Bridges the gap between the contacts API (which has photos) and the
// /// Matrix room list (which only has mxc:// avatars that require member
// /// state to be loaded).
// ///
// /// Populated in two places:
// ///   1. [RoomCreator.getOrCreateRoom] — when a contact is tapped
// ///   2. [ContactListNotifier] — when contacts are loaded/refreshed (warm cache)
// class ContactAvatarCache {
//   ContactAvatarCache._();

//   static final instance = ContactAvatarCache._();

//   /// matrixUserId → absolute picture URL
//   final _cache = <String, String>{};

//   /// Store [pictureUrl] for [matrixUserId].
//   /// Silently ignored if either value is null/empty.
//   void store(String matrixUserId, String? pictureUrl) {
//     if (matrixUserId.isEmpty) return;
//     if (pictureUrl == null || pictureUrl.isEmpty) return;
//     _cache[matrixUserId] = pictureUrl;
//   }

//   /// Returns the cached picture URL for [matrixUserId], or null if not found.
//   String? get(String? matrixUserId) {
//     if (matrixUserId == null || matrixUserId.isEmpty) return null;
//     return _cache[matrixUserId];
//   }

//   /// Clears the entire cache (e.g. on logout).
//   void clear() => _cache.clear();
// }
import 'package:zt_lib_chat/src/chat/domain/chat_contact.dart';
import 'package:zt_lib_chat/src/models/chat_contact.dart';

/// In-memory cache mapping Matrix user ID → avatar URL.
///
/// Populated from [ChatContact] list when contacts are loaded.
/// Used by [ChatRoomSummary.fromRoom] to resolve DM room avatars
/// without a network call.
///
/// ```dart
/// // Populate once when contacts load:
/// ContactAvatarCache.instance.populate(
///   contacts:    contacts,
///   environment: 'staging',
///   serverName:  'chat.staging.zenifytrip.com',
/// );
///
/// // Read anywhere:
/// final url = ContactAvatarCache.instance.get('@staging-uuid:server');
/// ```
class ContactAvatarCache {
  ContactAvatarCache._();
  static final instance = ContactAvatarCache._();

  // matrixUserId → avatarUrl
  final Map<String, String> _avatars = {};

  // matrixUserId → displayName
  final Map<String, String> _names = {};

  // ── Write ─────────────────────────────────────────────────────────────────

  /// Populate from a list of [ChatContact]s.
  ///
  /// Call this after [contactListProvider] loads its data.
  void populate({
    required List<ChatContact> contacts,
    required String environment,
    required String serverName,
  }) {
    for (final c in contacts) {
      final matrixId = c.matrixUserId(
        environment: environment,
        serverName: serverName,
      );
      if (c.picture != null && c.picture!.isNotEmpty) {
        _avatars[matrixId] = c.picture!;
      }
      if (c.fullName.isNotEmpty) {
        _names[matrixId] = c.fullName;
      }
    }
  }

  /// Manually set a single entry (e.g. from Matrix member profile fetch).
  void set(String matrixUserId, {String? avatarUrl, String? displayName}) {
    if (avatarUrl != null) _avatars[matrixUserId] = avatarUrl;
    if (displayName != null) _names[matrixUserId] = displayName;
  }

  /// Alias for [set] — stores avatar URL for a Matrix user ID.
  void store(String matrixUserId, String? avatarUrl) =>
      set(matrixUserId, avatarUrl: avatarUrl);

  void clear() {
    _avatars.clear();
    _names.clear();
  }

  // ── Read ──────────────────────────────────────────────────────────────────

  String? get(String matrixUserId) => _avatars[matrixUserId];
  String? getName(String matrixUserId) => _names[matrixUserId];
  bool has(String matrixUserId) => _avatars.containsKey(matrixUserId);
  bool hasName(String matrixUserId) => _names.containsKey(matrixUserId);
}
