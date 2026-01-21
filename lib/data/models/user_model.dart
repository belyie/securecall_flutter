import '../../domain/entities/user_entity.dart';

/// User model - data layer representation
class UserModel extends UserEntity {
  const UserModel({
    required super.id,
    required super.username,
    required super.name,
    super.photoUrl,
    required super.createdAt,
  });

  /// Create from JSON
  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] as String,
      username: json['username'] as String,
      name: json['name'] as String,
      photoUrl: json['photo_url'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  /// Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'username': username,
      'name': name,
      'photo_url': photoUrl,
      'created_at': createdAt.toIso8601String(),
    };
  }

  /// Create from entity
  factory UserModel.fromEntity(UserEntity entity) {
    return UserModel(
      id: entity.id,
      username: entity.username,
      name: entity.name,
      photoUrl: entity.photoUrl,
      createdAt: entity.createdAt,
    );
  }
}

/// Auth result model
class AuthResultModel extends AuthResultEntity {
  const AuthResultModel({
    required super.token,
    required super.refreshToken,
    required UserModel super.user,
  });

  /// Create from JSON
  factory AuthResultModel.fromJson(Map<String, dynamic> json) {
    return AuthResultModel(
      token: json['token'] as String,
      refreshToken: json['refresh_token'] as String,
      user: UserModel.fromJson(json['user'] as Map<String, dynamic>),
    );
  }
}
