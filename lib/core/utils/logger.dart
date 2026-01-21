import 'package:flutter/foundation.dart';

/// Application logger - only logs in debug mode
class AppLogger {
  static void debug(String message) {
    if (kDebugMode) {
      print('🔍 DEBUG: $message');
    }
  }
  
  static void info(String message) {
    if (kDebugMode) {
      print('ℹ️ INFO: $message');
    }
  }
  
  static void warning(String message) {
    if (kDebugMode) {
      print('⚠️ WARNING: $message');
    }
  }
  
  static void error(String message, [Object? error, StackTrace? stackTrace]) {
    if (kDebugMode) {
      print('❌ ERROR: $message');
      if (error != null) {
        print('   Exception: $error');
      }
      if (stackTrace != null) {
        print('   StackTrace: $stackTrace');
      }
    }
  }
  
  static void network(String method, String path, {int? statusCode, String? message}) {
    if (kDebugMode) {
      if (statusCode != null) {
        final emoji = statusCode >= 200 && statusCode < 300 ? '✅' : '❌';
        print('$emoji RESPONSE[$statusCode] => PATH: $path');
        if (message != null) print('   MESSAGE: $message');
      } else {
        print('🌐 REQUEST[$method] => PATH: $path');
      }
    }
  }
}
