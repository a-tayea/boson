import 'dart:developer' as developer;

/// Writes allowlisted diagnostic events.
///
/// [log] accepts only [unhandledFrameworkError], [unhandledPlatformError],
/// and [supabaseHealthFailed]. Metadata keys are only [exceptionType] and
/// [failureKind]: a Dart type name or a `Failure` subtype name. Any other
/// event is dropped. Any other key is dropped. There is no parameter for a
/// message, stack, URL, header, or body.
///
/// The composed line is still redacted. An email, a `+20` mobile, or a
/// bearer token inside an allowlisted value is replaced with `[redacted]`.
final class AppLogger {
  /// Creates a logger. Tests pass [sink]; otherwise the line goes to
  /// `dart:developer` `log`.
  AppLogger({void Function(String message)? sink})
    : _sink = sink ?? _writeDeveloperLog;

  /// Framework error recorded with its type name only.
  static const unhandledFrameworkError = 'unhandled_framework_error';

  /// Platform error recorded with its type name only.
  static const unhandledPlatformError = 'unhandled_platform_error';

  /// Auth health check failed.
  static const supabaseHealthFailed = 'supabase_health_failed';

  /// Dart type name of a caught object. Not `toString()` and not the message.
  static const exceptionType = 'exception_type';

  /// `Failure` subtype name, such as `NetworkFailure`.
  static const failureKind = 'failure_kind';

  static const _events = <String>{
    unhandledFrameworkError,
    unhandledPlatformError,
    supabaseHealthFailed,
  };

  /// Stable order, so equal metadata emits the same line.
  static const _metadataKeys = <String>[exceptionType, failureKind];

  final void Function(String message) _sink;

  /// Emits [event] plus the surviving metadata, or nothing if [event] is
  /// not allowlisted.
  void log(String event, [Map<String, String> metadata = const {}]) {
    if (!_events.contains(event)) {
      return;
    }

    final buffer = StringBuffer(event);
    for (final key in _metadataKeys) {
      final value = metadata[key];
      if (value == null) {
        continue;
      }
      buffer
        ..write(' ')
        ..write(key)
        ..write('=')
        ..write(value);
    }
    _sink(_redact(buffer.toString()));
  }

  /// Logs [unhandledFrameworkError] with [error]'s runtime type only.
  void logUnhandledFrameworkError(Object error) {
    log(unhandledFrameworkError, {exceptionType: error.runtimeType.toString()});
  }

  /// Logs [unhandledPlatformError] with [error]'s runtime type only.
  ///
  /// The stack is not a parameter, so it cannot be written.
  void logUnhandledPlatformError(Object error) {
    log(unhandledPlatformError, {exceptionType: error.runtimeType.toString()});
  }
}

void _writeDeveloperLog(String message) {
  developer.log(message);
}

final _email = RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}');

/// Canonical Egyptian mobile, plus the same digits with spaces or dashes.
final _egyptianMobile = RegExp(r'\+20[\s-]*(?:10|11|12|15)(?:[\s-]*\d){8}');

final _bearerToken = RegExp(r'Bearer\s+\S+', caseSensitive: false);

String _redact(String line) {
  return line
      .replaceAll(_email, '[redacted]')
      .replaceAll(_egyptianMobile, '[redacted]')
      .replaceAll(_bearerToken, '[redacted]');
}
