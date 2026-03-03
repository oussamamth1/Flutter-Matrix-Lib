import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Typed, namespaced wrapper around [FlutterSecureStorage].
///
/// Every key is prefixed with `ztchat_` so this library never collides
/// with the host app's own secure storage keys.
///
/// ## Two separate token spaces
///
/// | Space       | What                          | Keys                          |
/// |-------------|-------------------------------|-------------------------------|
/// | App tokens  | Host app identity & access    | `ztchat_app_*`                |
/// | Matrix tokens | Matrix session credentials  | `ztchat_matrix_*`             |
///
/// The Matrix access token and the main-app access token are completely
/// independent — refreshing one never affects the other.
class TokenStorage {
  static const _storage = FlutterSecureStorage(
    // Android: use EncryptedSharedPreferences
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    // iOS: accessible only when device is unlocked
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  // ── Key constants ────────────────────────────────────────────────────────────

  // Matrix session
  static const _kMatrixAccessToken = 'ztchat_matrix_access_token';
  static const _kMatrixUserId = 'ztchat_matrix_user_id';
  static const _kMatrixDeviceId = 'ztchat_matrix_device_id';
  static const _kMatrixHomeserver = 'ztchat_matrix_homeserver';

  // Matrix credentials for device rotation (relogin)
  static const _kMatrixUsername = 'ztchat_matrix_username';
  static const _kMatrixPassword = 'ztchat_matrix_password';

  // App identity (used for session change detection)
  static const _kAppUserId = 'ztchat_app_user_id';
  static const _kMatrixEnvironment = 'ztchat_matrix_environment';

  // ── Matrix session ───────────────────────────────────────────────────────────

  Future<void> saveMatrixAccessToken(String token) =>
      _storage.write(key: _kMatrixAccessToken, value: token);

  Future<String?> getMatrixAccessToken() =>
      _storage.read(key: _kMatrixAccessToken);

  Future<void> saveMatrixUserId(String userId) =>
      _storage.write(key: _kMatrixUserId, value: userId);

  Future<String?> getMatrixUserId() => _storage.read(key: _kMatrixUserId);

  Future<void> saveMatrixDeviceId(String deviceId) =>
      _storage.write(key: _kMatrixDeviceId, value: deviceId);

  Future<String?> getMatrixDeviceId() => _storage.read(key: _kMatrixDeviceId);

  Future<void> saveMatrixHomeserver(String homeserver) =>
      _storage.write(key: _kMatrixHomeserver, value: homeserver);

  Future<String?> getMatrixHomeserver() =>
      _storage.read(key: _kMatrixHomeserver);

  // ── Matrix credentials (device rotation) ────────────────────────────────────

  Future<void> saveMatrixUsername(String username) =>
      _storage.write(key: _kMatrixUsername, value: username);

  Future<String?> getMatrixUsername() => _storage.read(key: _kMatrixUsername);

  Future<void> saveMatrixPassword(String password) =>
      _storage.write(key: _kMatrixPassword, value: password);

  Future<String?> getMatrixPassword() => _storage.read(key: _kMatrixPassword);

  // ── App identity ─────────────────────────────────────────────────────────────

  Future<void> saveAppUserId(String userId) =>
      _storage.write(key: _kAppUserId, value: userId);

  Future<String?> getAppUserId() => _storage.read(key: _kAppUserId);

  Future<void> saveMatrixEnvironment(String env) =>
      _storage.write(key: _kMatrixEnvironment, value: env);

  Future<String?> getMatrixEnvironment() =>
      _storage.read(key: _kMatrixEnvironment);

  // ── Convenience: read full Matrix session ────────────────────────────────────

  /// Returns all four Matrix session fields in one call.
  /// Any field being null means the session is incomplete.
  Future<MatrixSession> readMatrixSession() async {
    final results = await Future.wait([
      _storage.read(key: _kMatrixAccessToken),
      _storage.read(key: _kMatrixUserId),
      _storage.read(key: _kMatrixDeviceId),
      _storage.read(key: _kMatrixHomeserver),
    ]);

    // Normalize homeserver — ensure https:// scheme is present.
    // Older stored values may be missing the scheme.
    final rawHs = results[3];
    final homeserver = rawHs == null
        ? null
        : rawHs.startsWith('http')
            ? rawHs
            : 'https://$rawHs';

    return MatrixSession(
      accessToken: results[0],
      userId: results[1],
      deviceId: results[2],
      homeserver: homeserver,
    );
  }

  // ── Clear ────────────────────────────────────────────────────────────────────

  /// Clear only Matrix session tokens.
  /// Keeps app identity so session-change detection still works.
  Future<void> clearMatrixSession() async {
    await Future.wait([
      _storage.delete(key: _kMatrixAccessToken),
      _storage.delete(key: _kMatrixUserId),
      _storage.delete(key: _kMatrixDeviceId),
      _storage.delete(key: _kMatrixHomeserver),
    ]);
  }

  /// Clear everything the library has ever written.
  /// Call this on logout.
  Future<void> clearAll() async {
    await Future.wait([
      _storage.delete(key: _kMatrixAccessToken),
      _storage.delete(key: _kMatrixUserId),
      _storage.delete(key: _kMatrixDeviceId),
      _storage.delete(key: _kMatrixHomeserver),
      _storage.delete(key: _kMatrixUsername),
      _storage.delete(key: _kMatrixPassword),
      _storage.delete(key: _kAppUserId),
      _storage.delete(key: _kMatrixEnvironment),
    ]);
  }
}

// ── Value object ─────────────────────────────────────────────────────────────

/// Holds the four fields that make up a complete Matrix session.
class MatrixSession {
  final String? accessToken;
  final String? userId;
  final String? deviceId;
  final String? homeserver;

  const MatrixSession({
    this.accessToken,
    this.userId,
    this.deviceId,
    this.homeserver,
  });

  /// True only when all four fields are present.
  bool get isComplete =>
      accessToken != null &&
      userId != null &&
      deviceId != null &&
      homeserver != null;

  /// False if any field is missing.
  bool get isIncomplete => !isComplete;

  @override
  String toString() => 'MatrixSession(userId=$userId, deviceId=$deviceId, '
      'homeserver=$homeserver, hasToken=${accessToken != null})';
}
