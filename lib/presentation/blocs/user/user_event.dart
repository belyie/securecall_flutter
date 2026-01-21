import 'package:equatable/equatable.dart';

/// Events for User search BLoC
abstract class UserEvent extends Equatable {
  const UserEvent();

  @override
  List<Object?> get props => [];
}

/// Search users by username
class UserSearchRequested extends UserEvent {
  final String query;

  const UserSearchRequested({required this.query});

  @override
  List<Object?> get props => [query];
}

/// Clear search results
class UserSearchCleared extends UserEvent {
  const UserSearchCleared();
}
