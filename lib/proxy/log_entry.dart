/// Data model for proxy server log entries.
///
/// Each log entry captures a timestamped event from the proxy server,
/// such as a new connection, data transfer, error, or status change.
library;

enum LogType {
  info,
  connection,
  data,
  error,
  warning,
}

class LogEntry {
  final DateTime timestamp;
  final LogType type;
  final String message;
  final int bytesTransferred;

  const LogEntry({
    required this.timestamp,
    required this.type,
    required this.message,
    this.bytesTransferred = 0,
  });

  /// Short timestamp for display in the log terminal (HH:mm:ss).
  String get timeString {
    final h = timestamp.hour.toString().padLeft(2, '0');
    final m = timestamp.minute.toString().padLeft(2, '0');
    final s = timestamp.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  /// Prefix tag for the log type.
  String get tag {
    switch (type) {
      case LogType.info:
        return 'INFO';
      case LogType.connection:
        return 'CONN';
      case LogType.data:
        return 'DATA';
      case LogType.error:
        return 'ERR ';
      case LogType.warning:
        return 'WARN';
    }
  }

  @override
  String toString() => '[$timeString] [$tag] $message';
}
