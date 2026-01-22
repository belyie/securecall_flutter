import '../../../core/error/exceptions.dart';
import '../../models/user_model.dart';
import 'dio_client.dart';

/// Auth remote data source interface
abstract class AuthRemoteDataSource {
  Future<AuthResultModel> login({
    required String username,
    required String password,
  });

  Future<AuthResultModel> register({
    required String username,
    required String password,
    required String name,
    String? photoUrl,
  });

  Future<void> logout(String refreshToken);

  Future<UserModel> getCurrentUser();

  Future<UserModel> updateProfile({
    String? name,
    String? photoUrl,
  });

  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  });

  Future<AuthResultModel> refreshToken(String refreshToken);

  Future<List<UserModel>> searchUsers(String query);
}

/// Auth remote data source implementation
class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final DioClient _dioClient;

  AuthRemoteDataSourceImpl(this._dioClient);

  @override
  Future<AuthResultModel> login({
    required String username,
    required String password,
  }) async {
    try {
      final response = await _dioClient.post<Map<String, dynamic>>(
        '/api/v1/auth/login',
        data: {
          'username': username,
          'password': password,
        },
      );

      return AuthResultModel.fromJson(response.data!);
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<AuthResultModel> register({
    required String username,
    required String password,
    required String name,
    String? photoUrl,
  }) async {
    try {
      final response = await _dioClient.post<Map<String, dynamic>>(
        '/api/v1/auth/register',
        data: {
          'username': username,
          'password': password,
          'name': name,
          if (photoUrl != null) 'photo_url': photoUrl,
        },
      );

      return AuthResultModel.fromJson(response.data!);
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<void> logout(String refreshToken) async {
    try {
      await _dioClient.post(
        '/api/v1/auth/logout',
        data: {'refresh_token': refreshToken},
      );
    } catch (_) {
      // Ignore logout errors
    }
  }

  @override
  Future<UserModel> getCurrentUser() async {
    try {
      final response = await _dioClient.get<Map<String, dynamic>>('/api/v1/me');
      return UserModel.fromJson(response.data!);
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<UserModel> updateProfile({
    String? name,
    String? photoUrl,
  }) async {
    try {
      final response = await _dioClient.put<Map<String, dynamic>>(
        '/api/v1/me',
        data: {
          if (name != null) 'name': name,
          if (photoUrl != null) 'photo_url': photoUrl,
        },
      );

      return UserModel.fromJson(response.data!);
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    try {
      await _dioClient.put(
        '/api/v1/me/password',
        data: {
          'old_password': oldPassword,
          'new_password': newPassword,
        },
      );
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<AuthResultModel> refreshToken(String refreshToken) async {
    try {
      final response = await _dioClient.post<Map<String, dynamic>>(
        '/api/v1/auth/refresh',
        data: {'refresh_token': refreshToken},
      );

      return AuthResultModel.fromJson(response.data!);
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<List<UserModel>> searchUsers(String query) async {
    try {
      final response = await _dioClient.get<Map<String, dynamic>>(
        '/api/v1/users/search',
        queryParameters: {'q': query},
      );

      final usersData = response.data?['users'] as List<dynamic>?;
      if (usersData == null) {
        return [];
      }
      return usersData
          .map((json) => UserModel.fromJson(json as Map<String, dynamic>))
          .toList();
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }
}
