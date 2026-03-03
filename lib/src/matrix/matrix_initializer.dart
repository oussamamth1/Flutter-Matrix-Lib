import 'package:http/http.dart' as http;
import 'package:matrix/matrix.dart';
import 'package:zt_lib_chat/src/auth/auth_service.dart';
import 'package:zt_lib_chat/src/auth/token_storage.dart';
import 'package:zt_lib_chat/src/internal/logging.dart';

/// Low-level Matrix client bootstrap utilities.
///
/// Responsibilities:
/// - Load stored credentials from [TokenStorage]
/// - Validate the stored access token via `whoami`
/// - Create and hydrate a [Client] from stored credentials
/// - Auto-join any pending room invites
///
/// This class is intentionally stateless — every method is static.
/// [MatrixClientService] owns the client instance; this class only
/// creates and validates it.
class MatrixInitializer {
  MatrixInitializer._();

  // ── Load credentials ─────────────────────────────────────────────────────────

  /// Load the current Matrix session from secure storage.
  static Future<MatrixSession> loadSession() => AuthService.getStoredSession();

  /// True if any of the four required fields is missing.
  static bool isSessionIncomplete(MatrixSession session) =>
      session.isIncomplete;

  // ── Token probe ──────────────────────────────────────────────────────────────

  /// Verify the stored access token is still accepted by the homeserver.
  ///
  /// Calls `GET /_matrix/client/v3/account/whoami`.
  ///
  /// Throws if:
  /// - Status 401 → token is expired or invalidated
  /// - Status 4xx/5xx → homeserver unreachable or broken
  ///
  /// Does NOT throw on network timeout — callers decide whether to
  /// treat a timeout as a hard failure or proceed optimistically.
  static Future<void> probeWhoAmI({
    required String homeserver,
    required String accessToken,
  }) async {
    var base = homeserver.trim().replaceAll(RegExp(r'/+$'), '');
    if (!base.startsWith('http://') && !base.startsWith('https://')) {
      base = 'https://$base';
    }
    final url = Uri.parse('$base/_matrix/client/v3/account/whoami');

    chatLog('[MatrixInitializer] probeWhoAmI → $url');

    final response = await http.get(
      url,
      headers: {'Authorization': 'Bearer $accessToken'},
    ).timeout(
      const Duration(seconds: 10),
      onTimeout: () {
        chatLog('[MatrixInitializer] whoami timed out — treating as invalid');
        throw MatrixInitException(
          'whoami timed out after 10 s — homeserver may be unreachable',
          type: MatrixInitFailureType.timeout,
        );
      },
    );

    chatLog('[MatrixInitializer] whoami status=${response.statusCode}');

    if (response.statusCode == 401) {
      throw MatrixInitException(
        'Access token rejected by homeserver (401)',
        type: MatrixInitFailureType.tokenInvalid,
      );
    }

    if (response.statusCode >= 400) {
      throw MatrixInitException(
        'whoami failed with status ${response.statusCode}',
        type: MatrixInitFailureType.serverError,
      );
    }
  }

  // ── Create client ────────────────────────────────────────────────────────────

  /// Create a [Client] from stored credentials without triggering a
  /// network login — we already have a valid access token.
  ///
  /// Uses [Client.init] with `newToken` to hydrate credentials directly,
  /// skipping the normal login flow.
  static Future<Client> createClient(MatrixSession session) async {
    assert(session.isComplete, 'createClient requires a complete session');

    final clientName = 'ztchat_${session.deviceId!.hashCode.abs()}';
    final homeserver = Uri.parse(session.homeserver!);

    chatLog('[MatrixInitializer] creating client '
        'name=$clientName userId=${session.userId} '
        'deviceId=${session.deviceId}');

    final client = Client(
      clientName,
      verificationMethods: const {}, // ✅ from old working code
    );

    client.homeserver = homeserver;

    await client.init(
      newToken: session.accessToken,
      newUserID: session.userId,
      newDeviceID: session.deviceId,
      newHomeserver: homeserver, // ✅ this was missing
      newDeviceName: 'Zenify Mobile',
      waitForFirstSync: false,
      waitUntilLoadCompletedLoaded: false,
    );

    chatLog('[MatrixInitializer] client ready '
        'userID=${client.userID} deviceID=${client.deviceID} '
        'loginState=${client.loginState}');

    return client;
  } // ── Auto-join invites ────────────────────────────────────────────────────────

  /// Join any rooms the user has been invited to but not yet joined.
  ///
  /// Called once after client creation and initial sync so the user
  /// automatically appears in rooms they were invited to while offline.
  ///
  /// Failures for individual rooms are logged and skipped — one bad
  /// invite never blocks the whole boot sequence.
  static Future<void> autoJoinInvites(Client client) async {
    final invited =
        client.rooms.where((r) => r.membership == Membership.invite).toList();

    if (invited.isEmpty) {
      chatLog('[MatrixInitializer] no pending invites');
      return;
    }

    chatLog('[MatrixInitializer] auto-joining ${invited.length} invite(s)');

    for (final room in invited) {
      try {
        await room.join();
        chatLog('[MatrixInitializer] joined ${room.id}');
      } catch (e) {
        // Log and continue — don't let one bad invite block boot
        chatLog('[MatrixInitializer] failed to join ${room.id}: $e');
      }
    }
  }
}

// ── Exception ─────────────────────────────────────────────────────────────────

enum MatrixInitFailureType {
  /// Stored credentials are missing or incomplete.
  missingCredentials,

  /// The access token was rejected by the homeserver (401).
  tokenInvalid,

  /// The homeserver returned a 4xx/5xx error.
  serverError,

  /// The whoami probe timed out.
  timeout,

  /// The Matrix SDK threw during client creation or init.
  clientCreationFailed,
}

/// Thrown by [MatrixInitializer] when any bootstrap step fails.
class MatrixInitException implements Exception {
  final String message;
  final MatrixInitFailureType type;

  const MatrixInitException(this.message, {required this.type});

  /// Whether the failure is recoverable by re-logging in with a new device.
  bool get isRecoverableByRelogin => type == MatrixInitFailureType.tokenInvalid;

  @override
  String toString() => 'MatrixInitException(${type.name}): $message';
}
