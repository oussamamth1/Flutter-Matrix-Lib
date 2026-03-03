import 'package:zt_lib_chat/src/internal/logging.dart';

/// Resolves a host-app `backendKey` to the Matrix environment string
/// expected by the backend's `/matrix/ensure` endpoint.
///
/// ## Why dynamic?
/// Different Zenify apps connect to different Matrix environments.
/// Rather than hardcoding a switch/case inside the lib, the host app
/// registers its own mappings at startup — the lib never needs to change.
///
/// ## Registration (3 ways — pick one)
///
/// ### Option A — inline in ZtChatConfig (recommended)
/// ```dart
/// ZtChatConfig(
///   backendKey: 'staging',
///   environmentMappings: {
///     'staging':             'staging',
///     'backendZenifyTrip':   'zenifytrip',
///     'backendSunshine':     'sunshine',
///     'backendTunisiePromo': 'tunisiepromo',
///   },
///   ...
/// )
/// ```
/// Registered automatically when `ZtChat.init` runs.
///
/// ### Option B — register once at app startup
/// ```dart
/// MatrixEnvironmentResolver.register({
///   'staging':           'staging',
///   'backendZenifyTrip': 'zenifytrip',
/// });
/// // later:
/// await ZtChat.init(config: ZtChatConfig(backendKey: 'staging', ...));
/// ```
///
/// ### Option C — identity fallback
/// If your backendKey IS the matrix environment string, enable the fallback:
/// ```dart
/// MatrixEnvironmentResolver.resolve('staging', allowIdentityFallback: true);
/// // returns 'staging' even if not registered
/// ```
class MatrixEnvironmentResolver {
  MatrixEnvironmentResolver._();

  static final Map<String, String> _registry = {};

  // ── Registration ─────────────────────────────────────────────────────────────

  /// Register one or more [backendKey] → [matrixEnvironment] mappings.
  ///
  /// Calling this multiple times merges — existing keys are overwritten,
  /// others are kept.
  static void register(Map<String, String> mappings) {
    _registry.addAll(mappings);
    chatLog('[MatrixEnvironmentResolver] registered ${mappings.length} '
        'mapping(s): ${mappings.keys.join(', ')}');
  }

  /// Register a single mapping.
  ///
  /// ```dart
  /// MatrixEnvironmentResolver.registerOne('myBackend', 'mymatrixenv');
  /// ```
  static void registerOne(String backendKey, String matrixEnvironment) {
    _registry[backendKey] = matrixEnvironment;
    chatLog('[MatrixEnvironmentResolver] registered '
        '"$backendKey" → "$matrixEnvironment"');
  }

  // ── Resolution ───────────────────────────────────────────────────────────────

  /// Resolve [backendKey] to a Matrix environment string.
  ///
  /// Resolution order:
  ///   1. Registered mappings (from [register] or [ZtChatConfig.environmentMappings])
  ///   2. Identity fallback — if [allowIdentityFallback] is true, returns
  ///      [backendKey] as-is when no mapping exists
  ///   3. [StateError] — if nothing matches and fallback is disabled
  ///
  /// Throws [StateError] with a clear message telling you exactly how to fix it.
  static String resolve(
    String backendKey, {
    bool allowIdentityFallback = false,
  }) {
    // 1. Registered mapping
    final resolved = _registry[backendKey];
    if (resolved != null) {
      chatLog('[MatrixEnvironmentResolver] "$backendKey" → "$resolved"');
      return resolved;
    }

    // 2. Identity fallback
    if (allowIdentityFallback) {
      chatLog('[MatrixEnvironmentResolver] "$backendKey" → "$backendKey" '
          '(identity fallback)');
      return backendKey;
    }

    // 3. Nothing matched — fail with a clear fix message
    final registered =
        _registry.isEmpty ? 'none registered yet' : _registry.keys.join(', ');

    throw StateError(
      '\n'
      '┌─ [zt_lib_chat] Unknown backendKey ─────────────────────────────┐\n'
      '│  backendKey:  "$backendKey"                                     \n'
      '│  registered:  $registered                                       \n'
      '├─ Fix ──────────────────────────────────────────────────────────┤\n'
      '│  Add it to ZtChatConfig.environmentMappings:                    \n'
      '│                                                                  \n'
      '│  environmentMappings: {                                          \n'
      '│    "$backendKey": "<your-matrix-env>",                          \n'
      '│  },                                                              \n'
      '│                                                                  \n'
      '│  OR call before ZtChat.init():                                   \n'
      '│  MatrixEnvironmentResolver.registerOne(                         \n'
      '│    "$backendKey", "<your-matrix-env>",                          \n'
      '│  );                                                              \n'
      '└────────────────────────────────────────────────────────────────┘',
    );
  }

  // ── Introspection ────────────────────────────────────────────────────────────

  /// All currently registered mappings — useful for debugging.
  static Map<String, String> get all => Map.unmodifiable(_registry);

  /// Whether [backendKey] has a registered mapping.
  static bool isRegistered(String backendKey) =>
      _registry.containsKey(backendKey);

  // ── Lifecycle ────────────────────────────────────────────────────────────────

  /// Clear all registered mappings.
  ///
  /// Primarily useful in tests — call in `setUp` / `tearDown`.
  static void clear() {
    _registry.clear();
    chatLog('[MatrixEnvironmentResolver] registry cleared');
  }
}

// ── Convenience function ──────────────────────────────────────────────────────

/// Top-level convenience — used internally by [ChatSession].
///
/// Equivalent to `MatrixEnvironmentResolver.resolve(backendKey)`.
String resolveMatrixEnvironment(String backendKey) =>
    MatrixEnvironmentResolver.resolve(backendKey);
