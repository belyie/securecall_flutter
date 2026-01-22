import 'package:dio/dio.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/error/exceptions.dart';
import '../../../core/utils/logger.dart';
import '../../../core/auth/token_manager.dart';

/// Callback for when user needs to be logged out
typedef OnUnauthorized = Future<void> Function();

/// Dio HTTP client wrapper with interceptors
class DioClient {
  late final Dio _dio;
  String? _authToken;
  TokenManager? _tokenManager;
  OnUnauthorized? onUnauthorized;

  DioClient({String? baseUrl}) {
    _dio = Dio(
      BaseOptions(
        baseUrl: baseUrl ?? AppConstants.authServerUrl,
        connectTimeout: AppConstants.connectionTimeout,
        receiveTimeout: AppConstants.receiveTimeout,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );
    
    _dio.interceptors.addAll([
      _AuthInterceptor(this),
      _LoggingInterceptor(),
      _TokenRefreshInterceptor(this),
    ]);
  }

  /// Set TokenManager for automatic token refresh
  void setTokenManager(TokenManager tokenManager) {
    _tokenManager = tokenManager;
  }

  /// Set authentication token
  void setToken(String? token) {
    _authToken = token;
  }

  /// Clear authentication token
  void clearToken() {
    _authToken = null;
  }

  /// Get current token
  String? get token => _authToken;
  
  /// Get TokenManager
  TokenManager? get tokenManager => _tokenManager;

  /// GET request
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    try {
      return await _dio.get<T>(
        path,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      );
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  /// POST request
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    try {
      return await _dio.post<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      );
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  /// PUT request
  Future<Response<T>> put<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    try {
      return await _dio.put<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      );
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  /// DELETE request
  Future<Response<T>> delete<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    try {
      return await _dio.delete<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      );
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  /// Handle Dio errors and convert to app exceptions
  AppException _handleDioError(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const NetworkException(message: 'Connection timeout');
      
      case DioExceptionType.connectionError:
        return const NetworkException(message: 'No internet connection');
      
      case DioExceptionType.badResponse:
        return _handleBadResponse(error.response);
      
      case DioExceptionType.cancel:
        return const AppException(message: 'Request cancelled');
      
      default:
        return AppException(message: error.message ?? 'Unknown error');
    }
  }

  AppException _handleBadResponse(Response? response) {
    if (response == null) {
      return const ServerException(message: 'No response from server');
    }

    final statusCode = response.statusCode;
    final data = response.data;
    
    // Extract error message and details
    String? message;
    String? details;
    if (data is Map) {
      message = data['error'] as String?;
      details = data['details'] as String?;
    }
    
    // Combine message and details for better error reporting
    final errorMessage = details != null && details.isNotEmpty
        ? '$message\n$details'
        : (message ?? 'Bad request');

    switch (statusCode) {
      case 400:
        return ServerException(
          message: errorMessage,
          statusCode: 400,
        );
      case 401:
        return AuthException(
          message: message ?? 'Unauthorized',
          statusCode: 401,
        );
      case 403:
        return AuthException.forbidden();
      case 404:
        return ServerException(
          message: message ?? 'Not found',
          statusCode: 404,
        );
      case 409:
        return ServerException(
          message: message ?? 'Conflict',
          statusCode: 409,
        );
      case 500:
      case 502:
      case 503:
        return ServerException(
          message: message ?? 'Server error',
          statusCode: statusCode,
        );
      default:
        return ServerException(
          message: message ?? 'Unknown error',
          statusCode: statusCode,
        );
    }
  }
}

/// Auth interceptor to add token to requests
class _AuthInterceptor extends Interceptor {
  final DioClient _client;

  _AuthInterceptor(this._client);

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    // Don't add token to public auth endpoints
    final path = options.path;
    if (path.contains('/auth/login') || 
        path.contains('/auth/register') ||
        path.contains('/auth/refresh')) {
      handler.next(options);
      return;
    }
    
    // Add token to protected endpoints
    final token = _client.token;
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }
}

/// Logging interceptor for debugging (only logs in debug mode)
class _LoggingInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    AppLogger.network(options.method, options.path);
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    AppLogger.network(
      response.requestOptions.method,
      response.requestOptions.path,
      statusCode: response.statusCode,
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    AppLogger.network(
      err.requestOptions.method,
      err.requestOptions.path,
      statusCode: err.response?.statusCode,
      message: err.message,
    );
    handler.next(err);
  }
}

/// Token refresh interceptor - handles 401 errors by refreshing token
class _TokenRefreshInterceptor extends Interceptor {
  final DioClient _client;

  _TokenRefreshInterceptor(this._client);

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    // Only handle 401 errors
    if (err.response?.statusCode != 401) {
      handler.next(err);
      return;
    }
    
    // Skip public auth endpoints that don't require/use tokens
    // These endpoints return 401 for invalid credentials, not expired tokens
    final path = err.requestOptions.path;
    if (path.contains('/auth/login') || 
        path.contains('/auth/register') ||
        path.contains('/auth/refresh')) {
      AppLogger.debug('Skipping token refresh for public auth endpoint: $path');
      handler.next(err);
      return;
    }
    
    // Skip if no token manager
    final tokenManager = _client.tokenManager;
    if (tokenManager == null) {
      handler.next(err);
      return;
    }
    
    // Skip if request didn't have a token (public endpoint)
    // If there's no Authorization header, this is not a token expiration issue
    final authHeader = err.requestOptions.headers['Authorization'];
    if (authHeader == null || !authHeader.toString().startsWith('Bearer ')) {
      AppLogger.debug('Skipping token refresh - request had no token');
      handler.next(err);
      return;
    }
    
    // Try to refresh the token
    final newToken = await tokenManager.handleUnauthorized();
    
    if (newToken == null) {
      // Refresh failed, trigger logout
      await _client.onUnauthorized?.call();
      handler.next(err);
      return;
    }
    
    // Update token in client
    _client.setToken(newToken);
    
    // Retry the original request with new token
    try {
      final options = err.requestOptions;
      options.headers['Authorization'] = 'Bearer $newToken';
      
      final response = await _client._dio.fetch(options);
      handler.resolve(response);
    } catch (e) {
      handler.next(err);
    }
  }
}
