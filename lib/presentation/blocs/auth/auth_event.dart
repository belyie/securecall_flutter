import 'package:equatable/equatable.dart';

/// Auth events
abstract class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

/// Check authentication status on app start
class AuthCheckRequested extends AuthEvent {
  const AuthCheckRequested();
}

/// Login event
class AuthLoginRequested extends AuthEvent {
  final String username;
  final String password;

  const AuthLoginRequested({
    required this.username,
    required this.password,
  });

  @override
  List<Object?> get props => [username, password];
}

/// Register event
class AuthRegisterRequested extends AuthEvent {
  final String displayName;
  final String username;
  final String password;
  final String? photoUrl;

  const AuthRegisterRequested({
    required this.displayName,
    required this.username,
    required this.password,
    this.photoUrl,
  });

  @override
  List<Object?> get props => [displayName, username, password, photoUrl];
}

/// Logout event
class AuthLogoutRequested extends AuthEvent {
  const AuthLogoutRequested();
}

/// Refresh user data
class AuthRefreshRequested extends AuthEvent {
  const AuthRefreshRequested();
}

/// Force logout (token expired, unauthorized, etc.)
class AuthForceLogoutRequested extends AuthEvent {
  final String reason;
  
  const AuthForceLogoutRequested({required this.reason});
  
  @override
  List<Object?> get props => [reason];
}
