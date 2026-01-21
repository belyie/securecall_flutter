import 'package:equatable/equatable.dart';
import '../../../domain/entities/user_entity.dart';

/// States for User search BLoC
class UserState extends Equatable {
  final UserSearchStatus status;
  final List<UserEntity> users;
  final String? errorMessage;

  const UserState({
    this.status = UserSearchStatus.initial,
    this.users = const [],
    this.errorMessage,
  });

  const UserState.initial() : this();

  const UserState.searching() : this(status: UserSearchStatus.searching);

  const UserState.loaded(List<UserEntity> users)
      : this(
          status: UserSearchStatus.loaded,
          users: users,
        );

  const UserState.error(String message)
      : this(
          status: UserSearchStatus.error,
          errorMessage: message,
        );

  @override
  List<Object?> get props => [status, users, errorMessage];
}

enum UserSearchStatus {
  initial,
  searching,
  loaded,
  error,
}
