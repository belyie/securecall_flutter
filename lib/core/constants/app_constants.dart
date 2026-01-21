import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Application-wide constants
/// 
/// Server configuration is read from .env file or build-time variables (--dart-define).
/// Priority: build-time variables > .env file > default values
abstract class AppConstants {
  // Server configuration from .env or build-time variables
  // Default values are safe for development (localhost)
  static String get serverHost {
    // First try build-time variable
    const envHost = String.fromEnvironment('SERVER_HOST');
    if (envHost.isNotEmpty) return envHost;
    
    // Then try .env file
    final dotEnvHost = dotenv.env['SERVER_HOST'];
    if (dotEnvHost != null && dotEnvHost.isNotEmpty) return dotEnvHost;
    
    // Default fallback
    return 'localhost';
  }
  
  static int get serverPort {
    // First try build-time variable
    const envPort = int.fromEnvironment('SERVER_PORT', defaultValue: 0);
    if (envPort > 0) return envPort;
    
    // Then try .env file
    final dotEnvPort = dotenv.env['SERVER_PORT'];
    if (dotEnvPort != null) {
      final port = int.tryParse(dotEnvPort);
      if (port != null && port > 0) return port;
    }
    
    // Default fallback
    return 8443;
  }
  
  // Protocol (can be overridden for development with http)
  static bool get useHttps {
    // First try build-time variable
    const envHttps = bool.fromEnvironment('USE_HTTPS', defaultValue: true);
    if (const String.fromEnvironment('USE_HTTPS').isNotEmpty) return envHttps;
    
    // Then try .env file
    final dotEnvHttps = dotenv.env['USE_HTTPS'];
    if (dotEnvHttps != null) {
      return dotEnvHttps.toLowerCase() == 'true';
    }
    
    // Default fallback
    return true;
  }
  
  // Computed URLs based on configuration
  static String get _protocol => useHttps ? 'https' : 'http';
  static String get _wsProtocol => useHttps ? 'wss' : 'ws';
  
  // API URLs (all through nginx reverse proxy)
  static String get baseUrl => '$_protocol://$serverHost:$serverPort';
  static String get authServerUrl => baseUrl;  // /api/v1/auth/*
  static String get signalingServerUrl => '$_wsProtocol://$serverHost:$serverPort/ws';
  static String get messageServerUrl => baseUrl;  // /api/v1/messages/*
  
  // ICE servers endpoint (returns TURN credentials dynamically)
  static String get iceServersUrl => '$baseUrl/api/v1/ice-servers';
  
  // Media files endpoint
  static String get mediaUrl => '$baseUrl/api/v1/media';
  
  // Timeouts
  static const Duration connectionTimeout = Duration(seconds: 30);
  static const Duration receiveTimeout = Duration(seconds: 30);
  
  // WebRTC - only public STUN server (TURN credentials fetched from server)
  static String get stunServer => 'stun:$serverHost:3478';
  
  // Storage keys
  static const String tokenKey = 'auth_token';
  static const String refreshTokenKey = 'refresh_token';
  static const String userIdKey = 'user_id';
  static const String identityKeyPrefix = 'identity_key_';
  static const String preKeyPrefix = 'pre_key_';
  static const String sessionPrefix = 'session_';
  
  // Pagination
  static const int defaultPageSize = 20;
  static const int maxPageSize = 100;
  
  // Validation
  static const int minUsernameLength = 3;
  static const int maxUsernameLength = 50;
  static const int minPasswordLength = 8;
  static const int maxNameLength = 100;
}
