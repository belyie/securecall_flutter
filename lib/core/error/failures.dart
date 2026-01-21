import 'package:equatable/equatable.dart';

/// Base failure class for error handling
abstract class Failure extends Equatable {
  final String message;
  final int? code;

  const Failure({required this.message, this.code});

  @override
  List<Object?> get props => [message, code];
}

/// Server-related failures
class ServerFailure extends Failure {
  const ServerFailure({required super.message, super.code});
}

/// Network-related failures
class NetworkFailure extends Failure {
  const NetworkFailure({
    super.message = 'Network error. Please check your connection.',
  });
}

/// Cache-related failures
class CacheFailure extends Failure {
  const CacheFailure({super.message = 'Cache error occurred.'});
}

/// Authentication failures
class AuthFailure extends Failure {
  const AuthFailure({required super.message, super.code});
  
  factory AuthFailure.invalidCredentials() {
    return const AuthFailure(message: 'Invalid credentials', code: 401);
  }
  
  factory AuthFailure.usernameTaken() {
    return const AuthFailure(message: 'Username already taken', code: 409);
  }
  
  factory AuthFailure.tokenExpired() {
    return const AuthFailure(message: 'Session expired. Please login again.', code: 401);
  }
}

/// Validation failures
class ValidationFailure extends Failure {
  const ValidationFailure({required super.message});
}

/// Encryption failures
class EncryptionFailure extends Failure {
  const EncryptionFailure({required super.message});
}

/// WebRTC failures
class WebRTCFailure extends Failure {
  const WebRTCFailure({required super.message});
}

/// Unknown failures
class UnknownFailure extends Failure {
  const UnknownFailure({super.message = 'An unknown error occurred.'});
}
