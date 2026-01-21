import 'package:equatable/equatable.dart';

/// User entity - domain layer representation
class UserEntity extends Equatable {
  final String id;
  final String username;
  final String name;
  final String? photoUrl;
  final DateTime createdAt;

  const UserEntity({
    required this.id,
    required this.username,
    required this.name,
    this.photoUrl,
    required this.createdAt,
  });

  /// Alias for photoUrl for avatar compatibility
  String? get avatarUrl => photoUrl;

  /// Get user initials for avatar
  String get initials {
    final parts = name.split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }

  @override
  List<Object?> get props => [id, username, name, photoUrl, createdAt];
}

/// Authentication result entity
class AuthResultEntity extends Equatable {
  final String token;
  final String refreshToken;
  final UserEntity user;

  const AuthResultEntity({
    required this.token,
    required this.refreshToken,
    required this.user,
  });

  @override
  List<Object?> get props => [token, refreshToken, user];
}
