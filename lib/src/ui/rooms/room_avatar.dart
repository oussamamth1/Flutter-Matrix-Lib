import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:zt_lib_chat/src/matrix/matrix_client_service.dart';

class RoomAvatar extends StatelessWidget {
  final String? avatarUrl;
  final String displayName;
  final bool isDirect;
  final double size;

  const RoomAvatar({
    super.key,
    required this.displayName,
    required this.isDirect,
    this.avatarUrl,
    this.size = 48,
  });

  /// Resolves mxc:// URIs to a downloadable https:// URL.
  /// Passes http(s):// URLs through unchanged.
  /// Returns null if unresolvable.
  /// Resolves mxc:// URIs to a downloadable https:// URL.
  /// Passes http(s):// URLs through unchanged.
  /// Returns null if unresolvable.
  String? get _resolvedUrl {
    final url = avatarUrl;
    if (url == null || url.isEmpty) return null;
    if (!url.startsWith('mxc://')) return url; // already http(s)

    final matrix = MatrixClientService();
    if (!matrix.isInitialized) return null;

    final homeserver = matrix.client.homeserver;
    if (homeserver == null) return null;

    // mxc://{serverName}/{mediaId}  →  strip the "mxc://" prefix
    final mxcPath =
        url.substring(6); // e.g. "chat.staging.zenifytrip.com/OWxtN..."

    // Build the thumbnail URL:
    // https://{homeserver}/_matrix/media/v3/thumbnail/{serverName}/{mediaId}?width=N&height=N&method=scale
    final thumbnailUri = Uri(
      scheme: homeserver.scheme,
      host: homeserver.host,
      port: homeserver.hasPort ? homeserver.port : null,
      path: '/_matrix/media/v3/thumbnail/$mxcPath',
      queryParameters: {
        'width': size.toInt().toString(),
        'height': size.toInt().toString(),
        'method': 'scale',
      },
    );

    return thumbnailUri.toString();
  }

  @override
  Widget build(BuildContext context) {
    final bg = _colorFromName(displayName);
    final initials = _initials(displayName);
    final resolvedUrl = _resolvedUrl;

    return SizedBox(
      width: size,
      height: size,
      child: ClipOval(
        child: resolvedUrl != null
            ? CachedNetworkImage(
                imageUrl: resolvedUrl,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => _FallbackAvatar(
                  initials: initials,
                  background: bg,
                  isDirect: isDirect,
                  size: size,
                ),
                placeholder: (_, __) => _PlaceholderAvatar(
                  background: bg,
                  size: size,
                ),
              )
            : _FallbackAvatar(
                initials: initials,
                background: bg,
                isDirect: isDirect,
                size: size,
              ),
      ),
    );
  }

  // ... rest unchanged

  // ── Helpers ──────────────────────────────────────────────────────────────────

  /// Deterministic colour from room name — same name always same colour.
  static Color _colorFromName(String name) {
    const palette = [
      Color(0xFF7986CB), // indigo
      Color(0xFF4DB6AC), // teal
      Color(0xFF81C784), // green
      Color(0xFFFFB74D), // orange
      Color(0xFFF06292), // pink
      Color(0xFF9575CD), // deep purple
      Color(0xFF4DD0E1), // cyan
      Color(0xFFDCE775), // lime
      Color(0xFFFF8A65), // deep orange
      Color(0xFF90A4AE), // blue grey
    ];

    if (name.isEmpty) return palette[0];
    final index = name.codeUnits.fold(0, (acc, c) => acc + c) % palette.length;
    return palette[index];
  }

  /// First letter of each word, max 2 characters.
  static String _initials(String name) {
    if (name.isEmpty) return '?';
    final words = name.trim().split(RegExp(r'\s+'));
    if (words.length == 1) return words[0][0].toUpperCase();
    return (words[0][0] + words[1][0]).toUpperCase();
  }
}

// ── Sub-widgets ───────────────────────────────────────────────────────────────

class _FallbackAvatar extends StatelessWidget {
  final String initials;
  final Color background;
  final bool isDirect;
  final double size;

  const _FallbackAvatar({
    required this.initials,
    required this.background,
    required this.isDirect,
    required this.size,
  });

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        color: background,
        child: Center(
          child: Text(
            initials,
            style: TextStyle(
              color: Colors.white,
              fontSize: size * 0.35,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
}

class _PlaceholderAvatar extends StatelessWidget {
  final Color background;
  final double size;

  const _PlaceholderAvatar({
    required this.background,
    required this.size,
  });

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        color: background.withOpacity(0.3),
      );
}
