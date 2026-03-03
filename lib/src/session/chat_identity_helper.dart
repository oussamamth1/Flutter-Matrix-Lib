/// Helper to derive a Matrix display name from host-app user data.
///
/// Decoupled from `zt_skeleton` — the host app provides user data
/// via [ZtChatConfig.getDisplayName], which can call this helper:
///
/// ```dart
/// getDisplayName: () async {
///   final data = await UserSession.getLight();
///   return ChatIdentityHelper.fromUserMap(data);
/// },
/// ```
class ChatIdentityHelper {
  ChatIdentityHelper._();

  /// Build a full display name from [firstName] and [lastName].
  ///
  /// Returns `null` if both are empty or null.
  ///
  /// ```dart
  /// ChatIdentityHelper.buildDisplayName(
  ///   firstName: 'Alice',
  ///   lastName: 'Smith',
  /// ); // → 'Alice Smith'
  /// ```
  static String? buildDisplayName({
    String? firstName,
    String? lastName,
  }) {
    final first = (firstName ?? '').trim();
    final last = (lastName ?? '').trim();
    final full = '$first $last'.trim();
    return full.isEmpty ? null : full;
  }

  /// Build display name from a raw user-data map containing
  /// `firstName` / `lastName` keys.
  ///
  /// This matches the shape returned by `UserSession.getLight()` in zt_skeleton,
  /// but the lib has no dependency on that package.
  ///
  /// Returns `null` if [data] is null or both name fields are empty.
  static String? fromUserMap(Map<String, dynamic>? data) {
    if (data == null) return null;
    return buildDisplayName(
      firstName: data['firstName'] as String?,
      lastName: data['lastName'] as String?,
    );
  }
}
