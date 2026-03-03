/// Formats a [DateTime] into a human-readable relative timestamp
/// for display in [RoomListTile].
///
/// Uses the same conventions as WhatsApp / Telegram:
/// - Today     → '14:32'
/// - Yesterday → 'Yesterday'
/// - This week → 'Mon', 'Tue', …
/// - Older     → '12/03/2024'
class TimestampFormatter {
  TimestampFormatter._();

  static const _weekdays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];
static String formatDate(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = DateTime(dt.year, dt.month, dt.day);
    if (d == today) return 'Today';
    if (d == today.subtract(const Duration(days: 1))) return 'Yesterday';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }
  static String format(DateTime time) {
    final now = DateTime.now();
    final local = time.toLocal();
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(local.year, local.month, local.day);

    final diff = today.difference(date).inDays;

    if (diff == 0) {
      // Today → show time
      final h = local.hour.toString().padLeft(2, '0');
      final m = local.minute.toString().padLeft(2, '0');
      return '$h:$m';
    }

    if (diff == 1) return 'Yesterday';

    if (diff < 7) {
      // This week → weekday name
      return _weekdays[local.weekday - 1];
    }

    // Older → short date
    final d = local.day.toString().padLeft(2, '0');
    final mo = local.month.toString().padLeft(2, '0');
    final y = local.year.toString().substring(2); // 2-digit year
    return '$d/$mo/$y';
  }
}
