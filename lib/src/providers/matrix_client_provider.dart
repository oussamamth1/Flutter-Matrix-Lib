import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:matrix/matrix.dart' show Client;
import 'package:zt_lib_chat/src/matrix/matrix_client_service.dart';

// Use relative import — avoids barrel re-export circular resolution
import 'chat_session_provider.dart';

/// Exposes the [MatrixClientService] singleton to the widget tree.
///
/// Returns `null` until the session is ready — widgets should guard:
/// ```dart
/// final matrix = ref.watch(matrixClientProvider);
/// if (matrix == null) return const SizedBox.shrink();
/// ```
final matrixClientProvider = Provider<MatrixClientService?>((ref) {
  final session = ref.watch(chatSessionProvider);
  if (!session.isReady) return null;

  final service = MatrixClientService();
  return service.isInitialized ? service : null;
});

/// Exposes the raw Matrix [Client] directly.
///
/// Returns `null` if the session is not ready.
/// ```dart
/// final client = ref.watch(rawMatrixClientProvider);
/// if (client == null) return;
/// final room = client.getRoomById(roomId);
/// ```
final rawMatrixClientProvider = Provider<Client?>((ref) {
  final service = ref.watch(matrixClientProvider);
  if (service == null || !service.isInitialized) return null;
  return service.client;
});
