import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zt_lib_chat/src/chat/data/contacts_repository_impl.dart';
import 'package:zt_lib_chat/src/chat/domain/chat_contact.dart';
import 'package:zt_lib_chat/src/chat/usecases/fetch_contacts_usecase.dart';
import 'package:zt_lib_chat/src/chat/usecases/get_or_create_room_usecase.dart';
import 'package:zt_lib_chat/src/config/zt_chat_config.dart';
import 'package:zt_lib_chat/src/internal/logging.dart';
import 'package:zt_lib_chat/src/matrix/contact_avatar_cache.dart';
import 'package:zt_lib_chat/src/models/chat_contact.dart';
import 'package:zt_lib_chat/zt_lib_chat.dart';

// ── State ─────────────────────────────────────────────────────────────────────

class ContactListState {
  final List<ChatContact> contacts;
  final bool isLoading;
  final Object? error;

  /// roomId being opened — used to show per-contact loading spinner
  final String? openingRoomForContactId;

  const ContactListState({
    this.contacts = const [],
    this.isLoading = false,
    this.error,
    this.openingRoomForContactId,
  });

  bool get isEmpty => contacts.isEmpty && !isLoading;
  bool get hasError => error != null;

  ContactListState copyWith({
    List<ChatContact>? contacts,
    bool? isLoading,
    Object? error,
    String? openingRoomForContactId,
    bool clearError = false,
    bool clearOpening = false,
  }) =>
      ContactListState(
        contacts: contacts ?? this.contacts,
        isLoading: isLoading ?? this.isLoading,
        error: clearError ? null : error ?? this.error,
        openingRoomForContactId: clearOpening
            ? null
            : openingRoomForContactId ?? this.openingRoomForContactId,
      );
}

// ── Notifier ──────────────────────────────────────────────────────────────────

class ContactListNotifier extends StateNotifier<ContactListState> {
  final Ref _ref;
  late final FetchContactsUseCase _fetchContacts;
  final _getOrCreateRoom = const GetOrCreateRoomUseCase();

  ContactListNotifier(this._ref)
      : super(const ContactListState(isLoading: true)) {
    final config = _ref.read(ztChatConfigProvider);
    final repo = ContactsRepositoryImpl(dio: config.dioClient.dio);
    _fetchContacts = FetchContactsUseCase(repo);
    _load();
  }

  // ── Load ────────────────────────────────────────────────────────────────────

  Future<void> _load() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final contacts = await _fetchContacts.execute();
      chatLog('[ContactListNotifier] loaded ${contacts.length} contacts');

      final config = _ref.read(ztChatConfigProvider);
      ContactAvatarCache.instance.populate(
        contacts: contacts,
        environment: config.environmentConfig.environment.name,
        serverName: config.environmentConfig.serverName,
      );

      state = ContactListState(contacts: contacts);
    } catch (e) {
      chatLog('[ContactListNotifier] error: $e');
      state = ContactListState(error: e);
    }
  }

  /// Pull-to-refresh.
  Future<void> refresh() => _load();

  /// Local search — does not hit the network.
  List<ChatContact> search(String query) {
    if (query.trim().isEmpty) return state.contacts;
    final q = query.toLowerCase();
    return state.contacts
        .where((c) =>
            c.fullName.toLowerCase().contains(q) ||
            (c.email?.toLowerCase().contains(q) ?? false))
        .toList();
  }

  // ── Open / create DM room ───────────────────────────────────────────────────

  /// Tapping a contact calls this.
  /// Returns the roomId on success, null on failure.
  Future<String?> openRoom(ChatContact contact) async {
    if (state.openingRoomForContactId != null) return null; // already busy

    state = state.copyWith(openingRoomForContactId: contact.id);

    try {
      final config = _ref.read(ztChatConfigProvider);
      final env = config.environmentConfig.environment.name; // 'staging'
      final serverName = config.environmentConfig.serverName;

      final roomId = await _getOrCreateRoom.execute(
        contact: contact,
        environment: env,
        serverName: serverName,
      );

      return roomId;
    } catch (e) {
      chatLog('[ContactListNotifier] openRoom error: $e');
      state = state.copyWith(error: e, clearOpening: true);
      return null;
    } finally {
      state = state.copyWith(clearOpening: true);
    }
  }
}

// ── Provider ──────────────────────────────────────────────────────────────────

final contactListProvider =
    StateNotifierProvider<ContactListNotifier, ContactListState>(
  (ref) => ContactListNotifier(ref),
);
