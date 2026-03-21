import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/utils/logger.dart';
import '../../../core/network/signaling_client.dart';
import '../../../core/auth/token_manager.dart';
import '../../../core/services/keys_upload_service.dart';
import '../../../domain/usecases/auth/login_usecase.dart';
import '../../../domain/usecases/auth/register_usecase.dart';
import '../../../domain/usecases/auth/logout_usecase.dart';
import '../../../domain/usecases/auth/get_current_user_usecase.dart';
import 'auth_event.dart';
import 'auth_state.dart';

/// Auth BLoC for managing authentication state
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final LoginUseCase loginUseCase;
  final RegisterUseCase registerUseCase;
  final LogoutUseCase logoutUseCase;
  final GetCurrentUserUseCase getCurrentUserUseCase;
  final SignalingClient _signaling;
  final TokenManager _tokenManager;
  final KeysUploadService _keysUploadService;

  AuthBloc({
    required this.loginUseCase,
    required this.registerUseCase,
    required this.logoutUseCase,
    required this.getCurrentUserUseCase,
    required SignalingClient signaling,
    required TokenManager tokenManager,
    required KeysUploadService keysUploadService,
  })  : _signaling = signaling,
        _tokenManager = tokenManager,
        _keysUploadService = keysUploadService,
        super(const AuthState.initial()) {
    on<AuthCheckRequested>(_onAuthCheckRequested);
    on<AuthLoginRequested>(_onLoginRequested);
    on<AuthRegisterRequested>(_onRegisterRequested);
    on<AuthLogoutRequested>(_onLogoutRequested);
    on<AuthRefreshRequested>(_onRefreshRequested);
    on<AuthForceLogoutRequested>(_onForceLogoutRequested);
  }

  Future<void> _onAuthCheckRequested(
    AuthCheckRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.loading());

    // First check if we have tokens - if not, skip API call
    if (!_tokenManager.hasTokens) {
      AppLogger.debug('No tokens found, skipping auth check');
      emit(const AuthState.unauthenticated());
      return;
    }

    // If we have tokens, try to get current user
    final result = await getCurrentUserUseCase();

    await result.fold(
      (failure) async {
        AppLogger.warning('Auth check failed: ${failure.message}');
        emit(const AuthState.unauthenticated());
      },
      (user) async {
        AppLogger.debug('Auth check successful: ${user.id}, ${user.username}');
        await _connectSignaling();
        if (!emit.isDone) {
          emit(AuthState.authenticated(user));
        }
      },
    );
  }

  Future<void> _onLoginRequested(
    AuthLoginRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.loading());

    final result = await loginUseCase(
      LoginParams(
        username: event.username,
        password: event.password,
      ),
    );

    await result.fold(
      (failure) async {
        emit(AuthState.error(failure.message));
      },
      (authResult) async {
        await _connectSignaling();
        if (!emit.isDone) {
          emit(AuthState.authenticated(authResult.user));
        }
      },
    );
  }

  Future<void> _onRegisterRequested(
    AuthRegisterRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.loading());

    final result = await registerUseCase(
      RegisterParams(
        username: event.username,
        password: event.password,
        name: event.displayName,
        photoUrl: event.photoUrl,
      ),
    );

    await result.fold(
      (failure) async {
        emit(AuthState.error(failure.message));
      },
      (authResult) async {
        await _connectSignaling();
        if (!emit.isDone) {
          emit(AuthState.authenticated(authResult.user));
        }
      },
    );
  }

  Future<void> _onLogoutRequested(
    AuthLogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.loading());

    _disconnectSignaling();
    await logoutUseCase();

    emit(const AuthState.unauthenticated());
  }

  Future<void> _onRefreshRequested(
    AuthRefreshRequested event,
    Emitter<AuthState> emit,
  ) async {
    final result = await getCurrentUserUseCase();

    result.fold(
      (failure) {
        // Don't change state on refresh failure
      },
      (user) => emit(state.copyWith(user: user)),
    );
  }
  
  Future<void> _onForceLogoutRequested(
    AuthForceLogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    AppLogger.warning('Force logout: ${event.reason}');
    
    _disconnectSignaling();
    // Clear local data
    await logoutUseCase();
    
    // Emit session expired state so UI can show appropriate message
    emit(AuthState.sessionExpired(event.reason));
  }
  
  /// Connect to signaling server and upload keys after authentication
  Future<void> _connectSignaling() async {
    try {
      final token = await _tokenManager.getValidToken();
      if (token != null) {
        await _signaling.connect(token);
        AppLogger.info('Signaling client connected');
        // Upload prekey bundle so others can send E2E-encrypted media/voice
        await _keysUploadService.ensureKeysUploaded();
      }
    } catch (e) {
      AppLogger.error('Failed to connect signaling client', e);
    }
  }
  
  /// Disconnect from signaling server
  void _disconnectSignaling() {
    try {
      _signaling.disconnect();
      AppLogger.info('Signaling client disconnected');
    } catch (e) {
      AppLogger.error('Failed to disconnect signaling client', e);
    }
  }
}
