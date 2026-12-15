import 'package:intl/intl.dart';

class LogEntry {
  final String message;
  final DateTime timestamp;

  LogEntry({required this.message, required this.timestamp});

  factory LogEntry.fromJson(Map<String, dynamic> json) {
    final rawTime = json["event_time"] ?? "";
    DateTime parsedTime;

    try {
      parsedTime = DateFormat("dd-MM-yyyy HH:mm:ss").parse(rawTime);
    } catch (_) {
      parsedTime = DateTime.now();
    }

    return LogEntry(
      message: json["event_name"] ?? "Unknown Event",
      timestamp: parsedTime,
    );
  }

  // ---------------------------------------------------------------------------
  // NEW: toJson Method
  // ---------------------------------------------------------------------------
  Map<String, dynamic> toJson() {
    return {
      "event_name": message,
      "event_time": DateFormat("dd-MM-yyyy HH:mm:ss").format(timestamp),
    };
  }
}

/// Logs of one calendar day, in the order they came.
class LogDay {
  LogDay(this.day, this.logs);
  final DateTime day;
  final List<LogEntry> logs;
}

/// Splits [logs] into days, keeping their order (a day seen again later
/// joins its first group).
List<LogDay> groupLogsByDay(List<LogEntry> logs) {
  final byDay = <DateTime, LogDay>{};
  for (final log in logs) {
    final ts = log.timestamp;
    final day = DateTime(ts.year, ts.month, ts.day);
    byDay.putIfAbsent(day, () => LogDay(day, [])).logs.add(log);
  }
  return byDay.values.toList();
}
