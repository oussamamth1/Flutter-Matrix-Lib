import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Runtime configuration for chat room behaviour.
/// Seeded by [ChatRoomScreen] from [ZtChatConfig] on init.
class ChatConfig {
  /// Messages fetched per page. Default: 20.
  final int historyCount;

  /// Pixels from top that triggers loading older messages. Default: 300.
  final double loadMoreThreshold;
final int historyRoomCount;

  const ChatConfig({
    this.historyCount = 20,
    this.loadMoreThreshold = 300,
this.historyRoomCount = 5,
  });

  ChatConfig copyWith({int? historyCount, double? loadMoreThreshold, int? historyRoomCount}) =>
      ChatConfig(
        historyCount: historyCount ?? this.historyCount,
        loadMoreThreshold: loadMoreThreshold ?? this.loadMoreThreshold,
historyRoomCount: historyRoomCount ?? this.historyRoomCount,
      );
}

class ChatConfigNotifier extends Notifier<ChatConfig> {
  @override
  ChatConfig build() => const ChatConfig();

  void setHistoryCount(int count) =>
      state = state.copyWith(historyCount: count);

  void setLoadMoreThreshold(double threshold) =>
      state = state.copyWith(loadMoreThreshold: threshold);

  void setHistoryRoomCount(int count) =>
      state = state.copyWith(historyRoomCount: count);

  void update(ChatConfig config) => state = config;
}

final chatConfigProvider =
    NotifierProvider<ChatConfigNotifier, ChatConfig>(ChatConfigNotifier.new);
