import 'package:flutter/foundation.dart';

class LoggerService {
  LoggerService._();

  static bool enabled = true;

  static void info(String message) {
    _log('INFO', message);
  }

  static void warning(String message) {
    _log('WARNING', message);
  }

  static void error(String message, [Object? error, StackTrace? stackTrace]) {
    if (!enabled) return;

    debugPrint('[ERROR] $message');

    if (error != null) {
      debugPrint('Error: $error');
    }

    if (stackTrace != null) {
      debugPrint('$stackTrace');
    }
  }

  static void _log(String level, String message) {
    if (!enabled) return;

    debugPrint('[$level] $message');
  }
}