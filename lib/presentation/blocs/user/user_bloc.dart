import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:rxdart/rxdart.dart';
import '../../../core/utils/logger.dart';
import '../../../data/datasources/remote/auth_remote_datasource.dart';
import '../../../domain/entities/user_entity.dart';
import 'user_event.dart';
import 'user_state.dart';

/// BLoC for managing user search
class UserBloc extends Bloc<UserEvent, UserState> {
  final AuthRemoteDataSource _authRemoteDataSource;

  UserBloc({
    required AuthRemoteDataSource authRemoteDataSource,
  })  : _authRemoteDataSource = authRemoteDataSource,
        super(const UserState.initial()) {
    // Используем трансформатор для debounce поисковых запросов
    on<UserSearchRequested>(
      _onSearchRequested,
      transformer: debounce(const Duration(milliseconds: 500)),
    );
    on<UserSearchCleared>(_onSearchCleared);
  }

  Future<void> _onSearchRequested(
    UserSearchRequested event,
    Emitter<UserState> emit,
  ) async {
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
  }

  void _onSearchCleared(
    UserSearchCleared event,
    Emitter<UserState> emit,
  ) {
    emit(const UserState.initial());
  }
}

/// Трансформатор для debounce событий
/// Применяет debounce и distinct к событиям перед их обработкой
EventTransformer<T> debounce<T>(Duration duration) {
  return (events, mapper) {
    return events
        .debounceTime(duration)
        .distinct()
        .switchMap(mapper);
  };
}
