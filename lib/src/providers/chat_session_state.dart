enum ChatSessionStatus {
  /// Not yet started.
  idle,

  /// [ChatSession.ensureReady] is running.
  initializing,

  /// Matrix client is ready — safe to use [roomListProvider].
  ready,

  /// Initialization failed — check [ChatSessionState.error].
  error,
}

/// Immutable state emitted by [chatSessionProvider].
class ChatSessionState {
  final ChatSessionStatus status;
  final Object? error;
  final StackTrace? stackTrace;

  const ChatSessionState({
    this.status = ChatSessionStatus.idle,
    this.error = null,
    this.stackTrace = null,
  });

  bool get isReady => status == ChatSessionStatus.ready;
  bool get isInitializing => status == ChatSessionStatus.initializing;
  bool get hasError => status == ChatSessionStatus.error;

  ChatSessionState copyWith({
    ChatSessionStatus? status,
    Object? error,
    StackTrace? stackTrace,
  }) =>
      ChatSessionState(
        status: status ?? this.status,
        error: error ?? this.error,
        stackTrace: stackTrace ?? this.stackTrace,
      );

  @override
  String toString() => 'ChatSessionState(status=$status, error=$error)';
}
