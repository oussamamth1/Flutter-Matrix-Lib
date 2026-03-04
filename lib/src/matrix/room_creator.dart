import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';
import 'package:matrix/matrix.dart';
import 'package:zt_lib_chat/src/chat/domain/chat_contact.dart';
import 'package:zt_lib_chat/src/internal/logging.dart';
import 'package:zt_lib_chat/src/matrix/contact_avatar_cache.dart';
import 'package:zt_lib_chat/src/matrix/matrix_client_service.dart';
import 'package:zt_lib_chat/src/models/chat_contact.dart';
import 'package:zt_lib_chat/zt_lib_chat.dart';

class RoomCreationException implements Exception {
  final String message;
  final int? statusCode;
  final dynamic body;

  RoomCreationException(
    this.message, {
    this.statusCode,
    this.body,
  });

  @override
  String toString() => message;
}

class RoomCreator {
  RoomCreator._();

  static Future<String?> getOrCreateRoom({
    required ChatContact contact,
    required String environment,
    required String serverName,
  }) async {
    // ✅ fix — use user account id
    final uid = contact.userId ?? contact.id;
    final matrixUserId = '@$environment-$uid:$serverName';

    ContactAvatarCache.instance.set(
      matrixUserId,
      avatarUrl: contact.picture,
      displayName: contact.fullName,
    );

    final matrix = MatrixClientService();
    if (!matrix.isInitialized) {
      chatLog('[RoomCreator] Matrix not initialized');
      return null;
    }

    final client = matrix.client;
    final matrixToken = client.accessToken;
    if (matrixToken == null || matrixToken.isEmpty) {
      chatLog('[RoomCreator] Matrix access token is missing');
      return null;
    }

    // ── 1. Existing room ──────────────────────────────────────────────────
    final existing = _findExistingDmRoom(client, matrixUserId) ??
        _findRoomInAccountData(client, matrixUserId);
    if (existing != null) {
      chatLog('[RoomCreator] reusing existing room: $existing');
      return existing;
    }

    // ── 2. Ensure invitee has a Matrix account ────────────────────────────
    // The invitee may never have opened the app. We call /ensure on their
    // behalf so the homeserver knows them before we invite them.
    await _ensureInvitee(contact: contact, environment: environment);

    // ── 3. Create room via backend ────────────────────────────────────────
    return _createViaBackend(
      client: client,
      matrixToken: matrixToken,
      matrixUserId: matrixUserId,
      contact: contact,
    );
  }

  // ── Ensure invitee ────────────────────────────────────────────────────────

  /// Calls the chat-manager /ensure endpoint for the invitee so their
  /// Matrix account exists before we try to invite them.
  /// Non-fatal — if this fails the room creation will still be attempted.
  static Future<void> _ensureInvitee({
    required ChatContact contact,
    required String environment,
  }) async {
    try {
      final config = GetIt.I<ZtChatConfig>();
      final dio = config.dioClient.dio;
      final chatManagerBaseUrl = config.environmentConfig.chatManagerBaseUrl;

      chatLog('[RoomCreator] ensuring invitee '
          '${contact.userId ?? contact.id} on Matrix...');

      final response = await dio.post<Map<String, dynamic>>(
        '$chatManagerBaseUrl/ensure',
        options: Options(
          validateStatus: (s) => s != null && s < 600,
          receiveDataWhenStatusError: true,
        ),
        data: {
          'environment': environment,
          'uuid': contact.userId ?? contact.id,
          'displayname': contact.fullName,
        },
      );

      chatLog('[RoomCreator] /ensure status=${response.statusCode} '
          'data=${response.data}');
    } catch (e) {
      chatLog('[RoomCreator] /ensure failed (non-fatal): $e');
    }
  }

  // ── Backend room creation ─────────────────────────────────────────────────

  static Future<String?> _createViaBackend({
    required Client client,
    required String matrixToken,
    required String matrixUserId,
    required ChatContact contact,
  }) async {
    try {
      final config = GetIt.I<ZtChatConfig>();
     // final dio = config.dioClient.dio;
      final chatManagerBaseUrl = config.environmentConfig.chatManagerBaseUrl;

      chatLog('[RoomCreator] POST $chatManagerBaseUrl/rooms/create '
          'invitee=$matrixUserId');
final dio = Dio(BaseOptions(
        baseUrl: chatManagerBaseUrl,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        validateStatus: (s) => s != null && s < 600,
        receiveDataWhenStatusError: true,
      ));

      chatLog('[RoomCreator] POST $chatManagerBaseUrl/rooms/create '
          'invitee=$matrixUserId');
      final response = await dio.post<Map<String, dynamic>>(
        '$chatManagerBaseUrl/rooms/create',
        options: Options(
          headers: {'Authorization': 'Bearer ${client.accessToken}'},
          validateStatus: (s) => s != null && s < 600,
          receiveDataWhenStatusError: true,
        ),
        data: {
          'invitee': matrixUserId,
          'name': contact.fullName,
          'inviteeDisplayName': contact.fullName,
        },
      );

      final status = response.statusCode ?? 0;
      chatLog('[RoomCreator] backend status=$status data=${response.data}');

      if (status == 201 || status == 409) {
        final roomId = response.data?['roomId']?.toString();
        if (roomId == null || roomId.isEmpty) {
          chatLog('[RoomCreator] empty roomId from backend');
          return null;
        }
        await _persistDirectMapping(client, matrixUserId, roomId);
        chatLog('[RoomCreator] room ready: $roomId');
        return roomId;
      }

      // Fallback: if backend failed (e.g. 500) but a DM already exists,
      // reuse that room instead of blocking the user.
      final existing =
          _findExistingDmRoom(client, matrixUserId) ?? _findRoomInAccountData(
            client,
            matrixUserId,
          );
      if (existing != null) {
        chatLog(
          '[RoomCreator] backend returned $status but found existing DM $existing, reusing it',
        );
        return existing;
      }

      final message = _buildBackendErrorMessage(status, response.data);
      chatLog(
        '[RoomCreator] backend returned $status — throwing RoomCreationException: $message',
      );
      throw RoomCreationException(
        message,
        statusCode: status,
        body: response.data,
      );
    } on DioException catch (e) {
      chatLog('[RoomCreator] DioException '
          'status=${e.response?.statusCode} body=${e.response?.data}');
      return _findExistingDmRoom(client, matrixUserId) ??
          _findRoomInAccountData(client, matrixUserId);
    } catch (e) {
      chatLog('[RoomCreator] unexpected error: $e');
      return null;
    }
  }

  static String _buildBackendErrorMessage(
    int status,
    Map<String, dynamic>? body,
  ) {
    final rawMessage = body?['message'] ?? body?['error'] ?? body?['detail'];
    final hasText = rawMessage is String && rawMessage.trim().isNotEmpty;

    if (status >= 500) {
      if (hasText) {
        return 'Server error ($status): ${rawMessage.toString()}';
      }
      return 'Server error ($status) while creating the conversation.';
    }

    if (hasText) {
      return rawMessage.toString();
    }

    return 'Unable to create the conversation (HTTP $status).';
  }

  // ── Helpers ───────────────────────────────────────────────────────────────
static String? _findExistingDmRoom(Client client, String matrixUserId) {
    chatLog('[RoomCreator] searching existing rooms for $matrixUserId');
    chatLog('[RoomCreator] total rooms: ${client.rooms.length}');

    for (final room in client.rooms) {
      chatLog(
          '[RoomCreator] checking room ${room.id} isDirect=${room.isDirectChat} directChatMatrixID=${room.directChatMatrixID}');

      if (!room.isDirectChat) continue;

      if (room.directChatMatrixID == matrixUserId) {
        chatLog('[RoomCreator] ✅ found via directChatMatrixID: ${room.id}');
        return room.id;
      }

      final members = room.getParticipants();
      if (members.any((m) => m.id == matrixUserId)) {
        chatLog('[RoomCreator] ✅ found via participants: ${room.id}');
        return room.id;
      }
    }

    chatLog('[RoomCreator] ❌ no existing room found');
    return null;
  }
  static String? _findRoomInAccountData(Client client, String matrixUserId) {
    final roomIds = client.directChats[matrixUserId];
    if (roomIds == null || roomIds.isEmpty) return null;
    final roomId = roomIds.last;
    chatLog('[RoomCreator] m.direct has room $roomId for $matrixUserId');
    return roomId;
  }

  static Future<void> _persistDirectMapping(
    Client client,
    String matrixUserId,
    String roomId,
  ) async {
    try {
      final updated = Map<String, dynamic>.from(client.directChats);
      final existing = List<String>.from(updated[matrixUserId] ?? []);
      if (!existing.contains(roomId)) existing.add(roomId);
      updated[matrixUserId] = existing;
      await client.setAccountData(client.userID!, 'm.direct', updated);
      chatLog('[RoomCreator] m.direct updated $matrixUserId → $roomId');
    } catch (e) {
      chatLog('[RoomCreator] warning: could not update m.direct: $e');
    }
  }
}
