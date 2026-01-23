import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/datasources/remote/dio_client.dart';
import '../../data/datasources/local/secure_storage_service.dart';
import '../../data/datasources/remote/auth_remote_datasource.dart';
import '../../data/datasources/remote/message_remote_datasource.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/usecases/auth/login_usecase.dart';
import '../../domain/usecases/auth/register_usecase.dart';
import '../../domain/usecases/auth/logout_usecase.dart';
import '../../domain/usecases/auth/get_current_user_usecase.dart';
import '../../presentation/blocs/auth/auth_bloc.dart';
import '../../presentation/blocs/auth/auth_event.dart';
import '../../presentation/blocs/call/call_bloc.dart';
import '../../presentation/blocs/chat/chat_bloc.dart';
import '../../presentation/blocs/chat_list/chat_list_bloc.dart';
import '../../presentation/blocs/user/user_bloc.dart';
import '../auth/token_manager.dart';
import '../constants/app_constants.dart';
import '../network/signaling_client.dart';
import '../../features/call/webrtc_service.dart';

final sl = GetIt.instance;

/// Global AuthBloc reference for force logout
AuthBloc? _authBlocRef;

/// Initialize all dependencies
Future<void> initDependencies() async {
  // External
  await _initExternal();
  
  // Core
  _initCore();
  
  // Data sources
  _initDataSources();
  
  // Token Manager (depends on data sources)
  _initTokenManager();
  
  // Repositories
  _initRepositories();
  
  // Use cases
  _initUseCases();
  
  // Blocs
  _initBlocs();
  
  // Initialize token manager from storage
  final tokenManager = sl<TokenManager>();
  await tokenManager.initialize();
  
  // Set token in DioClients after initialization
  if (tokenManager.accessToken != null) {
    final authClient = sl<DioClient>(instanceName: 'authClient');
    final messageClient = sl<DioClient>(instanceName: 'messageClient');
    authClient.setToken(tokenManager.accessToken);
    messageClient.setToken(tokenManager.accessToken);
  }
}

/// Set AuthBloc reference for force logout
void setAuthBlocReference(AuthBloc authBloc) {
  _authBlocRef = authBloc;
}

Future<void> _initExternal() async {
  // SharedPreferences
  final sharedPreferences = await SharedPreferences.getInstance();
  sl.registerLazySingleton(() => sharedPreferences);
}

void _initCore() {
  // Dio Client for Auth Server
  sl.registerLazySingleton<DioClient>(
    () => DioClient(baseUrl: AppConstants.authServerUrl),
    instanceName: 'authClient',
  );
  
  // Dio Client for Message Server
  sl.registerLazySingleton<DioClient>(
    () => DioClient(baseUrl: AppConstants.messageServerUrl),
    instanceName: 'messageClient',
  );
  
  // Signaling Client
  sl.registerLazySingleton<SignalingClient>(
    () => SignalingClient(serverUrl: AppConstants.signalingServerUrl),
  );
  
  // WebRTC Service
  sl.registerLazySingleton<WebRTCService>(
    () => WebRTCService(sl<SignalingClient>()),
  );
}

void _initTokenManager() {
  // Token Manager
  sl.registerLazySingleton<TokenManager>(
    () {
      final tokenManager = TokenManager(
        secureStorage: sl(),
        authRemoteDataSource: sl(),
      );
      
      // Set up force logout callback
      tokenManager.onForceLogout = (reason) {
        _authBlocRef?.add(AuthForceLogoutRequested(reason: reason));
      };
      
      return tokenManager;
    },
  );
  
  // Connect TokenManager to DioClients
  final authClient = sl<DioClient>(instanceName: 'authClient');
  final messageClient = sl<DioClient>(instanceName: 'messageClient');
  final tokenManager = sl<TokenManager>();
  
  authClient.setTokenManager(tokenManager);
  messageClient.setTokenManager(tokenManager);
  
  // Set up unauthorized callback
  authClient.onUnauthorized = () async {
    _authBlocRef?.add(const AuthForceLogoutRequested(reason: 'Session expired'));
  };
  messageClient.onUnauthorized = () async {
    _authBlocRef?.add(const AuthForceLogoutRequested(reason: 'Session expired'));
  };
}

void _initDataSources() {
  // Local
  sl.registerLazySingleton<SecureStorageService>(
    () => SecureStorageServiceImpl(),
  );
  
  // Remote
  sl.registerLazySingleton<AuthRemoteDataSource>(
    () => AuthRemoteDataSourceImpl(sl(instanceName: 'authClient')),
  );
  
  sl.registerLazySingleton<MessageRemoteDataSource>(
    () => MessageRemoteDataSourceImpl(sl(instanceName: 'messageClient')),
  );
}

void _initRepositories() {
  sl.registerLazySingleton<AuthRepository>(
    () => AuthRepositoryImpl(
      remoteDataSource: sl(),
      secureStorage: sl(),
      dioClient: sl(instanceName: 'authClient'),
      tokenManager: sl(),
    ),
  );
}

void _initUseCases() {
  // Auth use cases
  sl.registerLazySingleton(() => LoginUseCase(sl()));
  sl.registerLazySingleton(() => RegisterUseCase(sl()));
  sl.registerLazySingleton(() => LogoutUseCase(sl()));
  sl.registerLazySingleton(() => GetCurrentUserUseCase(sl()));
}

void _initBlocs() {
  sl.registerFactory(
    () => AuthBloc(
      loginUseCase: sl(),
      registerUseCase: sl(),
      logoutUseCase: sl(),
      getCurrentUserUseCase: sl(),
    ),
  );

  sl.registerFactory(
    () => CallBloc(
      webrtcService: sl(),
      signaling: sl(),
    ),
  );

  sl.registerFactory(
    () => ChatBloc(
      signaling: sl(),
    ),
  );

  sl.registerFactory(
    () => UserBloc(
      authRemoteDataSource: sl(),
    ),
  );

  sl.registerFactory(
    () => ChatListBloc(
      messageDataSource: sl(),
      signaling: sl(),
    ),
  );
}

/// Reset all dependencies (useful for testing or logout)
Future<void> resetDependencies() async {
  await sl.reset();
  await initDependencies();
}
