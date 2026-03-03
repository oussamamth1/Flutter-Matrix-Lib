import 'package:matrix/matrix.dart';
import 'package:zt_lib_chat/src/auth/token_storage.dart';
import 'package:zt_lib_chat/src/internal/logging.dart';

/// Manages Matrix authentication credentials.
///
/// Responsibilities:
/// - Save credentials returned by the backend `/matrix/ensure` endpoint
/// - Provide stored credentials to [MatrixInitializer]
/// - Rotate device when the Matrix access token is rejected (401)
/// - Full logout — wipe everything the library stored
///
/// ## Token independence
/// This service only touches Matrix tokens. The main-app access token
/// is owned entirely by the host app's DioClient/TokenService and is
/// never read or written here.
class AuthService {
  AuthService._();

  static final _tokens = TokenStorage();

  static String _normHs(String s) {
    var hs = s.trim().replaceAll(RegExp(r'/+$'), '');
    if (!hs.startsWith('http://') && !hs.startsWith('https://')) {
      hs = 'https://$hs';
    }
    return hs;
  }

  // ── Save from backend login response ─────────────────────────────────────────

  /// Persist credentials returned by `/matrix/ensure`.
  ///
  /// The backend can return the access token under either key:
  /// - `matrix_access_token`  ← Zenify backend convention
  /// - `access_token`         ← standard Matrix spec
  ///
  /// ```dart
  /// await AuthService.saveFromLoginResponse(loginResponse);
  /// ```
  static Future<void> saveFromLoginResponse(
    Map<String, dynamic> data, {
    String? fallbackHomeserver,
  }) async {
    final accessToken =
        (data['matrix_access_token'] ?? data['access_token']) as String?;
    final userId = data['user_id'] as String?;
    final deviceId = data['device_id'] as String?;

    // homeserver can come from multiple places depending on backend version
    final rawHomeserver =
        data['home_server'] ?? data['well_known']?['m.homeserver']?['base_url'];

    if (accessToken == null || userId == null || deviceId == null) {
      throw Exception(
        '[AuthService] Invalid Matrix login response — '
        'missing: ${[
          if (accessToken == null) 'access_token',
          if (userId == null) 'user_id',
          if (deviceId == null) 'device_id',
        ].join(', ')}',
      );
    }

    // Resolve homeserver priority:
    // 1. backend response  2. config fallback  3. stored  4. empty
    final storedHs = await _tokens.getMatrixHomeserver();
    final homeserver = rawHomeserver != null
        ? _normHs(rawHomeserver as String)
        : fallbackHomeserver != null
            ? _normHs(fallbackHomeserver)
            : storedHs ?? '';

    await Future.wait([
      _tokens.saveMatrixAccessToken(accessToken),
      _tokens.saveMatrixUserId(userId),
      _tokens.saveMatrixDeviceId(deviceId),
      _tokens.saveMatrixHomeserver(homeserver),
    ]);

    chatLog('[AuthService] credentials saved '
        'userId=$userId deviceId=$deviceId homeserver=$homeserver');
  }

  // ── Read stored credentials ───────────────────────────────────────────────────

  /// Read the current Matrix session from storage.
  ///
  /// Returns a [MatrixSession] — call `.isComplete` to check all fields exist.
  static Future<MatrixSession> getStoredSession() =>
      _tokens.readMatrixSession();

  // ── Device rotation ───────────────────────────────────────────────────────────

  /// Create a fresh Matrix device using the stored Matrix password.
  ///
  /// Called automatically by [MatrixInitializer] when a `whoami` probe
  /// returns 401 — meaning the stored access token has been invalidated
  /// on the homeserver side (e.g. server wiped sessions, device limit, etc.).
  ///
  /// Flow:
  /// 1. Read stored Matrix username + password
  /// 2. Clear the stale Matrix session tokens
  /// 3. Log in with password → get a brand-new device + access token
  /// 4. Persist the new credentials
  ///
  /// Returns `true` on success, `false` if credentials are missing or login fails.
  static Future<bool> reloginWithNewDevice() async {
    final session = await _tokens.readMatrixSession();
    final password = await _tokens.getMatrixPassword();
    final username = await _tokens.getMatrixUsername();

    // Need at minimum: homeserver + password + (userId OR username)
    final userField = session.userId ?? username;

    if (password == null || userField == null) {
      chatLog('[AuthService] reloginWithNewDevice: missing credentials '
          '(password=${password != null} userField=${userField != null})');
      return false;
    }

    if (session.homeserver == null) {
      chatLog('[AuthService] reloginWithNewDevice: homeserver not stored');
      return false;
    }

    // Clear stale Matrix session before attempting re-login
    await _tokens.clearMatrixSession();

    final bootstrap =
        Client('ztchat_device_rotate_${DateTime.now().millisecondsSinceEpoch}');
    bootstrap.homeserver = Uri.parse(session.homeserver!);

    try {
      chatLog('[AuthService] reloginWithNewDevice → logging in as $userField');

      final res = await bootstrap.login(
        LoginType.mLoginPassword,
        identifier: AuthenticationUserIdentifier(user: userField),
        password: password,
        initialDeviceDisplayName: 'Zenify Mobile',
      );

      await Future.wait([
        _tokens.saveMatrixAccessToken(res.accessToken),
        _tokens.saveMatrixUserId(res.userId),
        _tokens.saveMatrixDeviceId(res.deviceId),
      ]);

      chatLog('[AuthService] new device registered '
          'deviceId=${res.deviceId} userId=${res.userId}');
      return true;
    } catch (e) {
      chatLog('[AuthService] reloginWithNewDevice failed: $e');
      return false;
    } finally {
      try {
        await bootstrap.dispose();
      } catch (_) {}
    }
  }

  // ── Logout ────────────────────────────────────────────────────────────────────

  /// Full logout — wipe every key the library has written.
  ///
  /// Does NOT touch the host app's tokens — those are managed by the
  /// host app's own TokenService / DioClient.
  static Future<void> logout() async {
    await _tokens.clearAll();
    chatLog('[AuthService] logout complete — all ztchat_ keys cleared');
  }
}
