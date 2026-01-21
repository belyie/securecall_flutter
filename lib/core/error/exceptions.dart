/// Base exception class
class AppException implements Exception {
  final String message;
  final int? statusCode;

  const AppException({required this.message, this.statusCode});

  @override
  String toString() => 'AppException: $message (code: $statusCode)';
}

/// Server exception
class ServerException extends AppException {
  const ServerException({required super.message, super.statusCode});
}

/// Network exception (no internet, timeout, etc.)
class NetworkException extends AppException {
  const NetworkException({super.message = 'Network error occurred'});
}

/// Cache exception
class CacheException extends AppException {
  const CacheException({super.message = 'Cache error occurred'});
}

/// Authentication exception
class AuthException extends AppException {
  const AuthException({required super.message, super.statusCode});
  
  factory AuthException.invalidCredentials() {
    return const AuthException(message: 'Invalid credentials', statusCode: 401);
  }
  
  factory AuthException.unauthorized() {
    return const AuthException(message: 'Unauthorized', statusCode: 401);
  }
  
  factory AuthException.forbidden() {
    return const AuthException(message: 'Access forbidden', statusCode: 403);
  }
}

/// Validation exception
class ValidationException extends AppException {
  final Map<String, String>? fieldErrors;
  
  const ValidationException({
    required super.message,
    this.fieldErrors,
  });
}

/// Encryption exception
class EncryptionException extends AppException {
  const EncryptionException({required super.message});
}
