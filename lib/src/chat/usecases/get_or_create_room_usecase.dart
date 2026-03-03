import 'package:zt_lib_chat/src/internal/logging.dart';
import 'package:zt_lib_chat/src/matrix/matrix_client_service.dart';
import 'package:zt_lib_chat/src/chat/domain/chat_contact.dart';
import 'package:matrix/matrix.dart';

/// Gets an existing DM room or creates a new one with [contact].
///
/// Matrix userId pattern: @{environment}-{appUserId}:{serverName}
///
/// ```dart
/// final usecase = GetOrCreateRoomUseCase();
/// final roomId = await usecase.execute(
///   contact: contact,
///   environment: 'staging',
///   serverName: 'chat.staging.zenifytrip.com',
/// );
/// ```
class GetOrCreateRoomUseCase {
  const GetOrCreateRoomUseCase();

  Future<String?> execute({
    required ChatContact contact,
    required String environment,
    required String serverName,
  }) async {
    final contactUserId = contact.userId;
    if (contactUserId == null || contactUserId.isEmpty) {
      chatLog('[GetOrCreateRoomUseCase] contact has no userId');
      return null;
    }

    // Build Matrix userId: @{environment}-{appUserId}:{serverName}
    final matrixUserId = '@$environment-$contactUserId:$serverName';
    chatLog('[GetOrCreateRoomUseCase] target Matrix userId: $matrixUserId');

    final matrix = MatrixClientService();
    if (!matrix.isInitialized) {
      chatLog('[GetOrCreateRoomUseCase] Matrix not initialized');
      return null;
    }

    final client = matrix.client;

    // ── Reuse existing DM room ───────────────────────────────────────────────
    final existing = _findExistingDmRoom(client, matrixUserId);
    if (existing != null) {
      chatLog('[GetOrCreateRoomUseCase] reusing room: $existing');
      return existing;
    }

    // ── Create new DM room ───────────────────────────────────────────────────
    chatLog('[GetOrCreateRoomUseCase] creating new DM room with $matrixUserId');
    try {
      final roomId = await client.createRoom(
        isDirect: false,
        invite: [matrixUserId],
        preset: CreateRoomPreset.trustedPrivateChat,
        name: contact.fullName,
      );

      chatLog('[GetOrCreateRoomUseCase] room created: $roomId');
      return roomId;
    } catch (e) {
      chatLog('[GetOrCreateRoomUseCase] error: $e');
      return null;
    }
  }

  String? _findExistingDmRoom(Client client, String matrixUserId) {
    for (final room in client.rooms) {
      if (!room.isDirectChat) continue;
      final members = room.getParticipants();
      if (members.any((m) => m.id == matrixUserId)) {
        return room.id;
      }
    }
    return null;
  }
}
