// lib/src/chat/abstractions/chat_message.dart

enum ChatMessageType { text, audio, image, file }

enum ChatMessageStatus { sending, sent, error }

class ChatMessage {
  final String id;
  final String body;
  final String senderId;
  final DateTime timestamp;
  final ChatMessageType type;
  final String? replyToId;
  final String? editOfId;
  final ChatMessageStatus status;

  // ── Audio extras ───────────────────────────────────────
  final String? audioUrl; // remote URL (Firebase / S3)
  final String? audioLocalPath; // local path (Matrix encrypted download)
  final int? audioDurationMs; // duration in milliseconds

  // ── Image / file extras ────────────────────────────────
  final String? mediaUrl;
  final String? fileName;
  final int? fileSizeBytes;

  // ── Reply preview ──────────────────────────────────────
  final String? replyToBody; // cached body of replied message
  final String? replyToSender; // cached sender of replied message

  // ── Edit ──────────────────────────────────────────────
  final bool isEdited;
  final DateTime? editedAt;

  // ── Deleted ────────────────────────────────────────────
  final bool isDeleted;

  const ChatMessage({
    required this.id,
    required this.body,
    required this.senderId,
    required this.timestamp,
    this.type = ChatMessageType.text,
    this.replyToId,
    this.editOfId,
    this.status = ChatMessageStatus.sent,
    this.audioUrl,
    this.audioLocalPath,
    this.audioDurationMs,
    this.mediaUrl,
    this.fileName,
    this.fileSizeBytes,
    this.replyToBody,
    this.replyToSender,
    this.isEdited = false,
    this.editedAt,
    this.isDeleted = false,
  });

  // ── Helpers ────────────────────────────────────────────

  bool get isAudio => type == ChatMessageType.audio;
  bool get isImage => type == ChatMessageType.image;
  bool get isFile => type == ChatMessageType.file;
  bool get isText => type == ChatMessageType.text;
  bool get hasReply => replyToId != null;
  bool get isSending => status == ChatMessageStatus.sending;
  bool get hasFailed => status == ChatMessageStatus.error;

  /// Whether this message belongs to [currentUserId]
  bool isMe(String currentUserId) => senderId == currentUserId;

  /// Whether this message can be edited by [currentUserId]
  bool canEdit(String currentUserId) =>
      isMe(currentUserId) && !isDeleted && isText;

  /// Whether this message can be deleted by [currentUserId]
  bool canDelete(String currentUserId) => isMe(currentUserId) && !isDeleted;

  // ── copyWith ───────────────────────────────────────────

  ChatMessage copyWith({
    String? id,
    String? body,
    String? senderId,
    DateTime? timestamp,
    ChatMessageType? type,
    String? replyToId,
    String? editOfId,
    ChatMessageStatus? status,
    String? audioUrl,
    String? audioLocalPath,
    int? audioDurationMs,
    String? mediaUrl,
    String? fileName,
    int? fileSizeBytes,
    String? replyToBody,
    String? replyToSender,
    bool? isEdited,
    DateTime? editedAt,
    bool? isDeleted,
  }) =>
      ChatMessage(
        id: id ?? this.id,
        body: body ?? this.body,
        senderId: senderId ?? this.senderId,
        timestamp: timestamp ?? this.timestamp,
        type: type ?? this.type,
        replyToId: replyToId ?? this.replyToId,
        editOfId: editOfId ?? this.editOfId,
        status: status ?? this.status,
        audioUrl: audioUrl ?? this.audioUrl,
        audioLocalPath: audioLocalPath ?? this.audioLocalPath,
        audioDurationMs: audioDurationMs ?? this.audioDurationMs,
        mediaUrl: mediaUrl ?? this.mediaUrl,
        fileName: fileName ?? this.fileName,
        fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
        replyToBody: replyToBody ?? this.replyToBody,
        replyToSender: replyToSender ?? this.replyToSender,
        isEdited: isEdited ?? this.isEdited,
        editedAt: editedAt ?? this.editedAt,
        isDeleted: isDeleted ?? this.isDeleted,
      );

  // ── Equality ───────────────────────────────────────────

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChatMessage &&
          other.id == id &&
          other.status == status &&
          other.body == body &&
          other.isDeleted == isDeleted &&
          other.isEdited == isEdited;

  @override
  int get hashCode => Object.hash(id, status, body, isDeleted, isEdited);

  @override
  String toString() =>
      'ChatMessage(id=$id, type=$type, sender=$senderId, status=$status)';
}
