import 'package:dartz/dartz.dart';
import '../../core/auth/token_manager.dart';
import '../../core/error/exceptions.dart';
import '../../core/error/failures.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/local/secure_storage_service.dart';
import '../datasources/remote/auth_remote_datasource.dart';
import '../datasources/remote/dio_client.dart';

/// Auth repository implementation
class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource remoteDataSource;
  final SecureStorageService secureStorage;
  final DioClient dioClient;
  final TokenManager? tokenManager;

  AuthRepositoryImpl({
    required this.remoteDataSource,
    required this.secureStorage,
    required this.dioClient,
    this.tokenManager,
  });

  @override
  Future<Either<Failure, AuthResultEntity>> login({
    required String username,
    required String password,
  }) async {
    try {
      final result = await remoteDataSource.login(
        username: username,
        password: password,
      );

      // Save tokens via TokenManager
      await _saveTokens(result.token, result.refreshToken);
      await secureStorage.saveUserId(result.user.id);

      // Set token in dio client
      dioClient.setToken(result.token);

      return Right(result);
    } on AuthException catch (e) {
      return Left(AuthFailure(message: e.message, code: e.statusCode));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message, code: e.statusCode));
    } catch (e) {
      return Left(UnknownFailure(message: e.toString()));
    }
  }
  
  /// Helper to save tokens
  Future<void> _saveTokens(String accessToken, String refreshToken) async {
    if (tokenManager != null) {
      await tokenManager!.setTokens(
        accessToken: accessToken,
        refreshToken: refreshToken,
      );
    } else {
      await secureStorage.saveToken(accessToken);
      await secureStorage.saveRefreshToken(refreshToken);
    }
  }
  
  /// Helper to clear tokens
  Future<void> _clearTokens() async {
    if (tokenManager != null) {
      await tokenManager!.clearTokens();
    } else {
      await secureStorage.clearAuth();
    }
    dioClient.clearToken();
  }

  @override
  Future<Either<Failure, AuthResultEntity>> register({
    required String username,
    required String password,
    required String name,
    String? photoUrl,
  }) async {
    try {
      final result = await remoteDataSource.register(
        username: username,
        password: password,
        name: name,
        photoUrl: photoUrl,
      );

      // Save tokens via TokenManager
      await _saveTokens(result.token, result.refreshToken);
      await secureStorage.saveUserId(result.user.id);

      // Set token in dio client
      dioClient.setToken(result.token);

      return Right(result);
    } on AuthException catch (e) {
      return Left(AuthFailure(message: e.message, code: e.statusCode));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } on ServerException catch (e) {
      if (e.statusCode == 409) {
        return Left(AuthFailure.usernameTaken());
      }
      return Left(ServerFailure(message: e.message, code: e.statusCode));
    } catch (e) {
      return Left(UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> logout() async {
    try {
      final refreshToken = await secureStorage.getRefreshToken();
      if (refreshToken != null) {
        await remoteDataSource.logout(refreshToken);
      }

      // Clear local storage
      await _clearTokens();

      return const Right(null);
    } catch (e) {
      // Even if server logout fails, clear local data
      await _clearTokens();
      return const Right(null);
    }
  }

  @override
  Future<Either<Failure, UserEntity>> getCurrentUser() async {
    try {
      final user = await remoteDataSource.getCurrentUser();
      return Right(user);
    } on AuthException catch (e) {
      return Left(AuthFailure(message: e.message, code: e.statusCode));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message, code: e.statusCode));
    } catch (e) {
      return Left(UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, UserEntity>> updateProfile({
    String? name,
    String? photoUrl,
  }) async {
    try {
      final user = await remoteDataSource.updateProfile(
        name: name,
        photoUrl: photoUrl,
      );
      return Right(user);
    } on AuthException catch (e) {
      return Left(AuthFailure(message: e.message, code: e.statusCode));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message, code: e.statusCode));
    } catch (e) {
      return Left(UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    try {
      await remoteDataSource.changePassword(
        oldPassword: oldPassword,
        newPassword: newPassword,
      );
      return const Right(null);
    } on AuthException catch (e) {
      return Left(AuthFailure(message: e.message, code: e.statusCode));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message, code: e.statusCode));
    } catch (e) {
      return Left(UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, AuthResultEntity>> refreshToken() async {
    try {
      final refreshToken = await secureStorage.getRefreshToken();
      if (refreshToken == null) {
        return Left(AuthFailure.tokenExpired());
      }

      final result = await remoteDataSource.refreshToken(refreshToken);

      // Save new tokens
      await _saveTokens(result.token, result.refreshToken);

      // Update token in dio client
      dioClient.setToken(result.token);

      return Right(result);
    } on AuthException catch (e) {
      // On refresh failure, clear auth
      await _clearTokens();
      return Left(AuthFailure(message: e.message, code: e.statusCode));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } catch (e) {
      return Left(UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<bool> isLoggedIn() async {
    final token = await secureStorage.getToken();
    return token != null;
  }

  @override
  Future<Either<Failure, void>> restoreSession() async {
    try {
      final token = await secureStorage.getToken();
      if (token != null) {
        dioClient.setToken(token);
      }
      return const Right(null);
    } catch (e) {
      return Left(CacheFailure(message: e.toString()));
    }
  }
}
