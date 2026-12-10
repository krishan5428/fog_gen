import 'package:intl/intl.dart';

/// Short "how long ago" text for [time]: "just now", "5 min ago",
/// "3 h ago", "yesterday", "4 days ago", then the date ("2 Dec", or
/// "2 Dec 2025" in another year).
String timeAgo(DateTime time, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final diff = current.difference(time);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';

  final today = DateTime(current.year, current.month, current.day);
  final day = DateTime(time.year, time.month, time.day);
  final days = today.difference(day).inDays;
  if (days == 0) return '${diff.inHours} h ago';
  if (days == 1) return 'yesterday';
  if (days < 7) return '$days days ago';
  return time.year == current.year
      ? DateFormat('d MMM').format(time)
      : DateFormat('d MMM yyyy').format(time);
}
