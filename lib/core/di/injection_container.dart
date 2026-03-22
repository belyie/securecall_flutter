import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/datasources/remote/dio_client.dart';
import '../../data/datasources/local/secure_storage_service.dart';
import '../../data/datasources/remote/auth_remote_datasource.dart';
import '../../data/datasources/remote/keys_remote_datasource.dart';
import '../../data/datasources/remote/media_remote_datasource.dart';
import '../../data/datasources/remote/message_remote_datasource.dart';
import '../../data/datasources/remote/contact_remote_datasource.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../data/repositories/contact_repository_impl.dart';
import '../../data/repositories/media_repository_impl.dart';
import '../../data/repositories/message_repository_impl.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/repositories/contact_repository.dart';
import '../../domain/repositories/media_repository.dart';
import '../../domain/repositories/message_repository.dart';
import '../../domain/usecases/auth/login_usecase.dart';
import '../../domain/usecases/auth/register_usecase.dart';
import '../../domain/usecases/auth/logout_usecase.dart';
import '../../domain/usecases/auth/get_current_user_usecase.dart';
import '../../domain/usecases/contact/get_contacts_usecase.dart';
import '../../domain/usecases/contact/add_contact_usecase.dart';
import '../../domain/usecases/contact/remove_contact_usecase.dart';
import '../../domain/usecases/message/get_messages_usecase.dart';
import '../../domain/usecases/message/send_message_usecase.dart';
import '../../domain/usecases/message/send_voice_message_usecase.dart';
import '../../domain/usecases/message/mark_conversation_as_read_usecase.dart';
import '../../domain/usecases/message/get_conversation_list_usecase.dart';
import '../../domain/usecases/message/get_call_history_usecase.dart';
import '../../core/services/voice_record_service.dart';
import '../../core/services/keys_upload_service.dart';
import '../../core/services/sent_voice_cache.dart';
import '../../presentation/blocs/auth/auth_bloc.dart';
import '../../presentation/blocs/voice_record/voice_record_cubit.dart';
import '../../presentation/blocs/auth/auth_event.dart';
import '../../presentation/blocs/call/call_bloc.dart';
import '../../presentation/blocs/chat_list/chat_list_bloc.dart';
import '../../presentation/blocs/calls/calls_bloc.dart';
import '../../presentation/blocs/user/user_bloc.dart';
import '../../presentation/blocs/contacts/contacts_bloc.dart';
import '../auth/token_manager.dart';
import '../constants/app_constants.dart';
import '../network/signaling_client.dart';
import '../services/permission_service.dart';
import '../utils/logger.dart';
import '../../features/call/call_manager.dart';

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
  
  // Services (depends on data sources)
  _initServices();
  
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
  
  // Set token in DioClient and CallManager after initialization
  if (tokenManager.accessToken != null) {
    final dioClient = sl<DioClient>();
    dioClient.setToken(tokenManager.accessToken);
    CallManager.instance.setAuthToken(tokenManager.accessToken);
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
  // Single Dio Client for all API requests (auth and messages use same baseUrl)
  sl.registerLazySingleton<DioClient>(
    () => DioClient(baseUrl: AppConstants.baseUrl),
  );
  
  // Signaling Client
  sl.registerLazySingleton<SignalingClient>(
    () => SignalingClient(serverUrl: AppConstants.signalingServerUrl),
  );
  
  // Permission Service
  sl.registerLazySingleton<PermissionService>(
    () => PermissionService(),
  );
  
  // CallManager singleton - initialize with dependencies
  CallManager.instance.initialize(
    signaling: sl<SignalingClient>(),
    permissionService: sl<PermissionService>(),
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
  
  // Connect TokenManager to DioClient (after both are registered)
  final dioClient = sl<DioClient>();
  final tokenManager = sl<TokenManager>();
  
  // Set up token update callback to sync with DioClient and CallManager
  tokenManager.onTokenUpdated = (token) {
    dioClient.setToken(token);
    CallManager.instance.setAuthToken(token);
    AppLogger.debug('Token synced to DioClient and CallManager');
  };
  
  dioClient.setTokenManager(tokenManager);
  
  // Set up unauthorized callback
  dioClient.onUnauthorized = () async {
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
    () => AuthRemoteDataSourceImpl(sl<DioClient>()),
  );
  
  sl.registerLazySingleton<MessageRemoteDataSource>(
    () => MessageRemoteDataSourceImpl(sl<DioClient>()),
  );
  
  sl.registerLazySingleton<ContactRemoteDataSource>(
    () => ContactRemoteDataSourceImpl(sl<DioClient>()),
  );

  sl.registerLazySingleton<KeysRemoteDataSource>(
    () => KeysRemoteDataSourceImpl(sl<DioClient>()),
  );

  sl.registerLazySingleton<MediaRemoteDataSource>(
    () => MediaRemoteDataSourceImpl(
      sl<DioClient>(),
      sl<KeysRemoteDataSource>(),
      sl<SecureStorageService>(),
    ),
  );
}

void _initServices() {
  sl.registerLazySingleton<KeysUploadService>(
    () => KeysUploadService(sl<KeysRemoteDataSource>(), sl<SecureStorageService>()),
  );

  sl.registerLazySingleton<SentVoiceCache>(() => SentVoiceCache());
}

void _initRepositories() {
  sl.registerLazySingleton<AuthRepository>(
    () => AuthRepositoryImpl(
      remoteDataSource: sl(),
      secureStorage: sl(),
      dioClient: sl<DioClient>(),
      tokenManager: sl(),
    ),
  );
  
  sl.registerLazySingleton<ContactRepository>(
    () => ContactRepositoryImpl(
      remoteDataSource: sl(),
    ),
  );

  sl.registerLazySingleton<MessageRepository>(
    () => MessageRepositoryImpl(sl<MessageRemoteDataSource>()),
  );

  sl.registerLazySingleton<MediaRepository>(
    () => MediaRepositoryImpl(sl<MediaRemoteDataSource>(), sl<SentVoiceCache>()),
  );
}

void _initUseCases() {
  // Auth use cases
  sl.registerLazySingleton(() => LoginUseCase(sl()));
  sl.registerLazySingleton(() => RegisterUseCase(sl()));
  sl.registerLazySingleton(() => LogoutUseCase(sl()));
  sl.registerLazySingleton(() => GetCurrentUserUseCase(sl()));
  
  // Contact use cases
  sl.registerLazySingleton(() => GetContactsUseCase(sl()));
  sl.registerLazySingleton(() => AddContactUseCase(sl()));
  sl.registerLazySingleton(() => RemoveContactUseCase(sl()));

  // Message use cases
  sl.registerLazySingleton(() => GetMessagesUseCase(sl()));
  sl.registerLazySingleton(() => SendMessageUseCase(sl()));
  sl.registerLazySingleton(() => SendVoiceMessageUseCase(sl<MediaRepository>(), sl<MessageRepository>()));
  sl.registerLazySingleton(() => MarkConversationAsReadUseCase(sl()));
  sl.registerLazySingleton(() => GetConversationListUseCase(sl()));
  sl.registerLazySingleton(() => GetCallHistoryUseCase(sl()));
}

void _initBlocs() {
  sl.registerFactory(
    () => AuthBloc(
      loginUseCase: sl(),
      registerUseCase: sl(),
      logoutUseCase: sl(),
      getCurrentUserUseCase: sl(),
      signaling: sl(),
      tokenManager: sl(),
      keysUploadService: sl(),
    ),
  );

  // CallBloc - uses CallManager singleton internally
  sl.registerFactory(
    () => CallBloc(),
  );

  // ChatBloc is created per-screen in UI, not here

  sl.registerFactory<VoiceRecordService>(() => VoiceRecordService());
  sl.registerFactory<VoiceRecordCubit>(
    () => VoiceRecordCubit(
      recordService: sl<VoiceRecordService>(),
      permissionService: sl<PermissionService>(),
    ),
  );

  sl.registerFactory(
    () => UserBloc(
      authRemoteDataSource: sl(),
    ),
  );

  // ChatListBloc as singleton for global access
  sl.registerLazySingleton(
    () => ChatListBloc(
      getConversationListUseCase: sl(),
      signaling: sl(),
    ),
  );

  // CallsBloc - created per tab, uses GetCallHistoryUseCase
  sl.registerFactory(
    () => CallsBloc(getCallHistoryUseCase: sl()),
  );

  sl.registerFactory(
    () => ContactsBloc(
      getContactsUseCase: sl(),
      addContactUseCase: sl(),
      removeContactUseCase: sl(),
      signaling: sl<SignalingClient>(),
    ),
  );
}

/// Reset all dependencies (useful for testing or logout)
Future<void> resetDependencies() async {
  await sl.reset();
  await initDependencies();
}
