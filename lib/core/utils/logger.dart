import 'package:flutter/foundation.dart';

/// Application logger - only logs in debug mode
class AppLogger {
  static void debug(String message) {
    if (kDebugMode) {
      debugPrint('🔍 DEBUG: $message');
    }
  }
  
  static void info(String message) {
    if (kDebugMode) {
      debugPrint('ℹ️ INFO: $message');
    }
  }
  
  static void warning(String message) {
    if (kDebugMode) {
      debugPrint('⚠️ WARNING: $message');
    }
  }
  
  static void error(String message, [Object? error, StackTrace? stackTrace]) {
    if (kDebugMode) {
      debugPrint('❌ ERROR: $message');
      if (error != null) {
        debugPrint('   Exception: $error');
      }
      if (stackTrace != null) {
        debugPrint('   StackTrace: $stackTrace');
      }
    }
  }
  
  static void network(String method, String path, {int? statusCode, String? message}) {
    if (kDebugMode) {
      if (statusCode != null) {
        final emoji = statusCode >= 200 && statusCode < 300 ? '✅' : '❌';
        debugPrint('$emoji [$statusCode] $method $path');
        if (message != null) debugPrint('   $message');
      } else {
        debugPrint('🌐 $method $path');
      }
    }
  }

  /// Log network request - compact format
  static void networkRequest({
    required String method,
    required String url,
    Map<String, Object?>? headers,
    Map<String, Object?>? queryParameters,
    Object? data,
  }) {
    if (!kDebugMode) return;

    final queryStr = queryParameters != null && queryParameters.isNotEmpty
        ? '?${queryParameters.entries.map((e) => '${e.key}=${e.value}').join('&')}'
        : '';
    debugPrint('🌐 $method $url$queryStr');
  }

  /// Log network response - compact format
  static void networkResponse({
    required String method,
    required String url,
    required int statusCode,
    Map<String, List<String>>? headers,
    Object? data,
    String? dataType,
    Duration? duration,
  }) {
    if (!kDebugMode) return;

    final emoji = statusCode >= 200 && statusCode < 300 ? '✅' : '❌';
    final durationStr = duration != null ? ' (${duration.inMilliseconds}ms)' : '';
    debugPrint('$emoji [$statusCode] $method $url$durationStr');
  }

  /// Log network error - compact format
  static void networkError({
    required String method,
    required String url,
    int statusCode = 0,
    Map<String, List<String>>? headers,
    String? error,
    dynamic responseData,
    Duration? duration,
  }) {
    if (!kDebugMode) return;

    final statusStr = statusCode > 0 ? ' [$statusCode]' : '';
    final durationStr = duration != null ? ' (${duration.inMilliseconds}ms)' : '';
    final errorStr = error != null ? ': $error' : '';
    debugPrint('❌ ERROR$statusStr $method $url$durationStr$errorStr');
  }
}
