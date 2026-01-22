import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/utils/logger.dart';
import '../../../data/datasources/remote/auth_remote_datasource.dart';
import '../../../domain/entities/user_entity.dart';
import 'user_event.dart';
import 'user_state.dart';

/// BLoC for managing user search
class UserBloc extends Bloc<UserEvent, UserState> {
  final AuthRemoteDataSource _authRemoteDataSource;
  Timer? _debounceTimer;

  UserBloc({
    required AuthRemoteDataSource authRemoteDataSource,
  })  : _authRemoteDataSource = authRemoteDataSource,
        super(const UserState.initial()) {
    on<UserSearchRequested>(_onSearchRequested);
    on<UserSearchCleared>(_onSearchCleared);
  }

  Future<void> _onSearchRequested(
    UserSearchRequested event,
    Emitter<UserState> emit,
  ) async {
    // Debounce search requests
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () async {
      if (event.query.trim().isEmpty) {
        emit(const UserState.initial());
        return;
      }

      emit(const UserState.searching());

      try {
        final users = await _authRemoteDataSource.searchUsers(event.query.trim());
        // UserModel extends UserEntity, so we can use them directly
        final userEntities = users.cast<UserEntity>().toList();
        emit(UserState.loaded(userEntities));
      } catch (e) {
        AppLogger.error('Failed to search users', e);
        emit(UserState.error('Ошибка поиска: $e'));
      }
    });
  }

  void _onSearchCleared(
    UserSearchCleared event,
    Emitter<UserState> emit,
  ) {
    _debounceTimer?.cancel();
    emit(const UserState.initial());
  }

  @override
  Future<void> close() {
    _debounceTimer?.cancel();
    return super.close();
  }
}
