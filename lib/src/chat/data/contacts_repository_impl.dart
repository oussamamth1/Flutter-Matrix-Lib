import 'package:dio/dio.dart';
import 'package:zt_lib_chat/src/chat/domain/chat_contact.dart';
import 'package:zt_lib_chat/src/chat/domain/contacts_repository.dart';
import 'package:zt_lib_chat/src/internal/logging.dart';

/// Implements [ContactsRepository] using the backend REST API.
///
/// Uses the host app's Dio instance — auth headers are already
/// attached by the host app's interceptors.
class ContactsRepositoryImpl implements ContactsRepository {
  final Dio _dio;

  const ContactsRepositoryImpl({required Dio dio}) : _dio = dio;

  // ── Travellers ──────────────────────────────────────────────────────────────

  @override
  Future<List<ChatContact>> fetchTravellers({
    String? filter,
    int? page,
    int? limit,
  }) async {
    final hasFilter = (filter ?? '').trim().isNotEmpty;
    final path = hasFilter ? '/travellers/search' : '/travellers';

    try {
      final response = await _dio.get<dynamic>(
        path,
        queryParameters: {
          if (hasFilter) 'filter': filter!.trim(),
          if (page != null) 'page': page,
          if (limit != null) 'limit': limit,
        },
      );
      chatLog(
          '[ContactsRepository] fetchTravellers status=${response.statusCode}');
      return _parse(response.data, ChatContactKind.traveller);
    } catch (e) {
      chatLog('[ContactsRepository] fetchTravellers error: $e');
      return [];
    }
  }

  // ── Guides ──────────────────────────────────────────────────────────────────

  @override
  Future<List<ChatContact>> fetchGuides({
    int? page,
    int? limit,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        '/tourist-guides',
        queryParameters: {
          if (page != null) 'page': page,
          if (limit != null) 'limit': limit,
        },
      );
      chatLog('[ContactsRepository] fetchGuides status=${response.statusCode}');
      return _parse(response.data, ChatContactKind.guide);
    } catch (e) {
      chatLog('[ContactsRepository] fetchGuides error: $e');
      return [];
    }
  }

  // ── Parsing ─────────────────────────────────────────────────────────────────

  List<ChatContact> _parse(dynamic data, ChatContactKind kind) {
    final List items = (data is Map && data['results'] is List)
        ? data['results'] as List
        : (data is List ? data : <dynamic>[]);

    return items
        .whereType<Map>()
        .map((j) => _map(j, kind))
        .whereType<ChatContact>()
        .toList();
  }

  ChatContact? _map(Map<dynamic, dynamic> j, ChatContactKind kind) {
    final id = (j['id'] ?? j['uuid'] ?? '').toString();

    // Travellers: userId comes from nested user.id (backend does inner join)
    // Guides: userId is a flat top-level field
    final userId = ((j['user'] is Map ? j['user']['id'] : null) ??
            j['userId'] ??
            j['accountId'])
        ?.toString();

    chatLog('[ContactsRepository] _map id=$id userId=$userId kind=$kind');

    // Build full name:
    // Guides → flat "name" field
    // Travellers → nested user.firstName + user.lastName
    // Fallback → flat firstName + lastName at top level
    final fullName = (j['fullName'] ??
            j['name'] ??
            (j['user'] is Map
                ? [
                    (j['user']['firstName'] ?? '').toString(),
                    (j['user']['lastName'] ?? '').toString(),
                  ].where((s) => s.isNotEmpty).join(' ')
                : null) ??
            (() {
              final first = (j['firstName'] ?? '').toString();
              final last = (j['lastName'] ?? '').toString();
              final name = [first, last].where((s) => s.isNotEmpty).join(' ');
              return name.isNotEmpty ? name : null;
            })() ??
            j['username'] ??
            '')
        .toString();

    if (id.isEmpty || fullName.isEmpty) return null;

    // Picture:
    // Guides → flat "photo" field (relative path)
    // Travellers → nested user.picture
    final rawPicture = (j['photo'] ??
            j['picture'] ??
            (j['user'] is Map ? j['user']['picture'] : null) ??
            j['avatar'] ??
            j['imageUrl'])
        ?.toString();

    return ChatContact(
      id: id,
      userId: userId,
      fullName: fullName,
      email: (j['email'] ??
              (j['user'] is Map ? j['user']['email'] : null) ??
              j['mail'])
          ?.toString(),
      picture: _resolveUrl(rawPicture),
      code: (j['code'] ?? j['reference'] ?? j['shortCode'])?.toString(),
      kind: kind,
    );
  }

  // ── URL resolution ──────────────────────────────────────────────────────────

  /// Turns a relative path like "/assets/uploads/..." into a full URL.
  /// Asset paths are served from the root host, not the /api base path.
  String? _resolveUrl(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;

    final baseUri = Uri.tryParse(_dio.options.baseUrl);
    if (baseUri == null) return null;

    // Assets are at the root host — drop any base path (e.g. "/api")
    final host = '${baseUri.scheme}://${baseUri.host}';
    final path = raw.startsWith('/') ? raw : '/$raw';
    return '$host$path';
  }
}
