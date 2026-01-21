import 'package:securecall_flutter/core/network/api_client.dart';
import 'package:securecall_flutter/core/storage/secure_storage.dart';

class User {
  final String id;
  final String username;
  final String name;
  final String? photoUrl;
  final DateTime createdAt;

  User({
    required this.id,
    required this.username,
    required this.name,
    this.photoUrl,
    required this.createdAt,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] as String,
      username: json['username'] as String,
      name: json['name'] as String,
      photoUrl: json['photo_url'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class AuthResult {
  final String token;
  final String refreshToken;
  final User user;

  AuthResult({
    required this.token,
    required this.refreshToken,
    required this.user,
  });

  factory AuthResult.fromJson(Map<String, dynamic> json) {
    return AuthResult(
      token: json['token'] as String,
      refreshToken: json['refresh_token'] as String,
      user: User.fromJson(json['user'] as Map<String, dynamic>),
    );
  }
}

class AuthService {
  final ApiClient _apiClient;

  AuthService(this._apiClient);

  Future<AuthResult> register({
    required String username,
    required String password,
    required String name,
    String? photoUrl,
  }) async {
    final response = await _apiClient.post('/api/v1/auth/register', {
      'username': username,
      'password': password,
      'name': name,
      if (photoUrl != null) 'photo_url': photoUrl,
    });

    final result = AuthResult.fromJson(response);
    
    // Save tokens
    await SecureStorage.saveToken(result.token);
    await SecureStorage.saveRefreshToken(result.refreshToken);
    await SecureStorage.saveUserId(result.user.id);
    
    // Set token in API client
    _apiClient.setToken(result.token);

    return result;
  }

  Future<AuthResult> login({
    required String username,
    required String password,
  }) async {
    final response = await _apiClient.post('/api/v1/auth/login', {
      'username': username,
      'password': password,
    });

    final result = AuthResult.fromJson(response);
    
    // Save tokens
    await SecureStorage.saveToken(result.token);
    await SecureStorage.saveRefreshToken(result.refreshToken);
    await SecureStorage.saveUserId(result.user.id);
    
    // Set token in API client
    _apiClient.setToken(result.token);

    return result;
  }

  Future<AuthResult?> refreshToken() async {
    final refreshToken = await SecureStorage.getRefreshToken();
    if (refreshToken == null) return null;

    try {
      final response = await _apiClient.post('/api/v1/auth/refresh', {
        'refresh_token': refreshToken,
      });

      final result = AuthResult.fromJson(response);
      
      // Save new tokens
      await SecureStorage.saveToken(result.token);
      await SecureStorage.saveRefreshToken(result.refreshToken);
      
      // Set token in API client
      _apiClient.setToken(result.token);

      return result;
    } catch (e) {
      return null;
    }
  }

  Future<void> logout() async {
    final refreshToken = await SecureStorage.getRefreshToken();
    if (refreshToken != null) {
      try {
        await _apiClient.post('/api/v1/auth/logout', {
          'refresh_token': refreshToken,
        });
      } catch (_) {
        // Ignore errors during logout
      }
    }

    await SecureStorage.clearAuth();
    _apiClient.clearToken();
  }

  Future<User?> getCurrentUser() async {
    try {
      final response = await _apiClient.get('/api/v1/me');
      return User.fromJson(response);
    } catch (e) {
      return null;
    }
  }

  Future<User> updateProfile({
    String? name,
    String? photoUrl,
  }) async {
    final response = await _apiClient.put('/api/v1/me', {
      if (name != null) 'name': name,
      if (photoUrl != null) 'photo_url': photoUrl,
    });
    return User.fromJson(response);
  }

  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    await _apiClient.put('/api/v1/me/password', {
      'old_password': oldPassword,
      'new_password': newPassword,
    });
  }

  Future<bool> isLoggedIn() async {
    final token = await SecureStorage.getToken();
    return token != null;
  }

  Future<void> restoreSession() async {
    final token = await SecureStorage.getToken();
    if (token != null) {
      _apiClient.setToken(token);
    }
  }
}
