import 'package:dartz/dartz.dart';
import '../../core/error/failures.dart';
import '../entities/user_entity.dart';

/// Auth repository interface - domain layer contract
abstract class AuthRepository {
  /// Login with username and password
  Future<Either<Failure, AuthResultEntity>> login({
    required String username,
    required String password,
  });

  /// Register a new user
  Future<Either<Failure, AuthResultEntity>> register({
    required String username,
    required String password,
    required String name,
    String? photoUrl,
  });

  /// Logout current user
  Future<Either<Failure, void>> logout();

  /// Get current authenticated user
  Future<Either<Failure, UserEntity>> getCurrentUser();

  /// Update user profile
  Future<Either<Failure, UserEntity>> updateProfile({
    String? name,
    String? photoUrl,
  });

  /// Change password
  Future<Either<Failure, void>> changePassword({
    required String oldPassword,
    required String newPassword,
  });

  /// Refresh authentication token
  Future<Either<Failure, AuthResultEntity>> refreshToken();

  /// Check if user is logged in
  Future<bool> isLoggedIn();

  /// Restore session from storage
  Future<Either<Failure, void>> restoreSession();
}
