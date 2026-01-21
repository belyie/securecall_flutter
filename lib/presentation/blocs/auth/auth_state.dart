import 'package:equatable/equatable.dart';
import '../../../domain/entities/user_entity.dart';

/// Auth state
enum AuthStatus {
  initial,
  loading,
  authenticated,
  unauthenticated,
  error,
  sessionExpired,  // Token expired, user was logged out
}

class AuthState extends Equatable {
  final AuthStatus status;
  final UserEntity? user;
  final String? errorMessage;

  const AuthState({
    this.status = AuthStatus.initial,
    this.user,
    this.errorMessage,
  });

  /// Initial state
  const AuthState.initial() : this();

  /// Loading state
  const AuthState.loading()
      : this(status: AuthStatus.loading);

  /// Authenticated state
  const AuthState.authenticated(UserEntity user)
      : this(
          status: AuthStatus.authenticated,
          user: user,
        );

  /// Unauthenticated state
  const AuthState.unauthenticated()
      : this(status: AuthStatus.unauthenticated);

  /// Error state
  const AuthState.error(String message)
      : this(
          status: AuthStatus.error,
          errorMessage: message,
        );
  
  /// Session expired state (force logout)
  const AuthState.sessionExpired(String reason)
      : this(
          status: AuthStatus.sessionExpired,
          errorMessage: reason,
        );

  /// Copy with
  AuthState copyWith({
    AuthStatus? status,
    UserEntity? user,
    String? errorMessage,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  /// Check if authenticated
  bool get isAuthenticated => status == AuthStatus.authenticated;

  /// Check if loading
  bool get isLoading => status == AuthStatus.loading;

  /// Check if has error
  bool get hasError => status == AuthStatus.error;
  
  /// Check if session expired
  bool get isSessionExpired => status == AuthStatus.sessionExpired;

  @override
  List<Object?> get props => [status, user, errorMessage];
}
