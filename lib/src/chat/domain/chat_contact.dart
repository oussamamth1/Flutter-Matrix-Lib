import 'package:freezed_annotation/freezed_annotation.dart';

part 'chat_contact.freezed.dart';
part 'chat_contact.g.dart';

enum ChatContactKind { traveller, guide, unknown }

@freezed
class ChatContact with _$ChatContact {
  const ChatContact._(); // ← enables custom methods on freezed class

  const factory ChatContact({
    /// App entity id (traveller/guide record id)
    required String id,

    /// App user account id — used to build Matrix userId.
    /// Falls back to [id] if null.
    String? userId,
    required String fullName,
    String? email,
    String? picture,
    String? code,
    @Default(ChatContactKind.unknown) ChatContactKind kind,
  }) = _ChatContact;

  factory ChatContact.fromJson(Map<String, dynamic> json) =>
      _$ChatContactFromJson(json);

  /// Build the Matrix user ID for this contact.
  ///
  /// Uses [userId] if set, otherwise falls back to [id].
  /// Mirrors the backend /matrix/ensure pattern:
  /// `@{environment}-{uuid}:{serverName}`
  String matrixUserId({
    required String environment,
    required String serverName,
  }) =>
      '@$environment-${userId}:$serverName';

  /// Alias for [matrixUserId].
  String getMatrixUserId({
    required String environment,
    required String serverName,
  }) =>
      matrixUserId(environment: environment, serverName: serverName);
}
