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
    try {
      // Safe parsing with null checks
      final id = json['id']?.toString() ?? '';
      if (id.isEmpty) {
        throw const FormatException('Missing required field: id');
      }
      
      final username = json['username']?.toString() ?? '';
      if (username.isEmpty) {
        throw const FormatException('Missing required field: username');
      }
      
      final name = json['name']?.toString() ?? '';
      if (name.isEmpty) {
        throw const FormatException('Missing required field: name');
      }
      
      final photoUrl = json['photo_url'] as String?;
      
      // Parse created_at safely
      DateTime createdAt;
      final createdAtValue = json['created_at'];
      if (createdAtValue == null) {
        // If created_at is missing, try to use updated_at or current time
        final updatedAtValue = json['updated_at'];
        if (updatedAtValue != null) {
          if (updatedAtValue is String) {
            createdAt = DateTime.parse(updatedAtValue);
          } else {
            createdAt = DateTime.parse(updatedAtValue.toString());
          }
        } else {
          createdAt = DateTime.now();
        }
      } else if (createdAtValue is String) {
        try {
          createdAt = DateTime.parse(createdAtValue);
        } catch (e) {
          createdAt = DateTime.now();
        }
      } else {
        try {
          createdAt = DateTime.parse(createdAtValue.toString());
        } catch (e) {
          createdAt = DateTime.now();
        }
      }
      
      return UserModel(
        id: id,
        username: username,
        name: name,
        photoUrl: photoUrl,
        createdAt: createdAt,
      );
    } catch (e, stackTrace) {
      throw FormatException(
        'Failed to parse UserModel from JSON: $json. Error: $e\nStackTrace: $stackTrace',
        json,
      );
    }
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
