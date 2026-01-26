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
  
  /// Retry a request with updated options
  /// Used by token refresh interceptor
  Future<Response<T>> retryRequest<T>(RequestOptions options) async {
    return await _dio.fetch<T>(options);
  }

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
        return const NetworkException(message: 'Connection timeout. Please check your internet connection.');
      
      case DioExceptionType.connectionError:
        // Check for specific error types
        final errorMessage = error.message ?? '';
        if (errorMessage.contains('Failed host lookup') || 
            errorMessage.contains('host lookup')) {
          // DNS error - server domain cannot be resolved
          return const ServerException(
            message: 'Server is unreachable. The server domain cannot be found. Please check if the server is running and accessible.',
            statusCode: null,
          );
        } else if (errorMessage.contains('Connection refused') ||
                   errorMessage.contains('connection refused')) {
          // Server is not accepting connections
          return const ServerException(
            message: 'Server is not responding. The server may be down or not accepting connections.',
            statusCode: null,
          );
        } else {
          // General connection error
          return const NetworkException(message: 'No internet connection. Please check your network settings.');
        }
      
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
        return const ServerException(
          message: 'Internal server error. Something went wrong on the server. Please try again later or contact support.',
          statusCode: 500,
        );
      case 502:
        return const ServerException(
          message: 'Bad gateway. The server is acting as a gateway and received an invalid response. The server may be temporarily unavailable.',
          statusCode: 502,
        );
      case 503:
        return const ServerException(
          message: 'Service unavailable. The server is temporarily unable to handle the request. Please try again later.',
          statusCode: 503,
        );
      default:
        return ServerException(
          message: message ?? 'Server error occurred',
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
    // Prefer TokenManager token (always up-to-date) over cached token
    String? token;
    final tokenManager = _client.tokenManager;
    if (tokenManager != null) {
      token = tokenManager.accessToken;
    } else {
      // Fallback to cached token if TokenManager not available
      token = _client.token;
    }
    
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }
}

/// Logging interceptor for debugging (only logs in debug mode)
class _LoggingInterceptor extends Interceptor {
  final Map<String, DateTime> _requestTimestamps = {};

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final requestId = '${options.method}_${options.path}_${DateTime.now().millisecondsSinceEpoch}';
    _requestTimestamps[requestId] = DateTime.now();
    options.extra['requestId'] = requestId;

    final fullUrl = '${options.baseUrl}${options.path}';
    
    AppLogger.networkRequest(
      method: options.method,
      url: fullUrl,
      headers: options.headers,
      queryParameters: options.queryParameters,
      data: options.data,
    );
    
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final requestId = response.requestOptions.extra['requestId'] as String?;
    final startTime = requestId != null ? _requestTimestamps.remove(requestId) : null;
    final duration = startTime != null 
        ? DateTime.now().difference(startTime)
        : null;

    final fullUrl = '${response.requestOptions.baseUrl}${response.requestOptions.path}';
    
    AppLogger.networkResponse(
      method: response.requestOptions.method,
      url: fullUrl,
      statusCode: response.statusCode ?? 0,
      headers: response.headers.map,
      data: response.data,
      dataType: response.data?.runtimeType.toString(),
      duration: duration,
    );
    
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final requestId = err.requestOptions.extra['requestId'] as String?;
    final startTime = requestId != null ? _requestTimestamps.remove(requestId) : null;
    final duration = startTime != null 
        ? DateTime.now().difference(startTime)
        : null;

    final fullUrl = '${err.requestOptions.baseUrl}${err.requestOptions.path}';
    
    // Детальное логирование ошибки для отладки
    AppLogger.debug('Network error details:');
    AppLogger.debug('  Type: ${err.type}');
    AppLogger.debug('  Message: ${err.message}');
    AppLogger.debug('  Error: ${err.error}');
    AppLogger.debug('  Response: ${err.response?.statusCode}');
    AppLogger.debug('  StackTrace: ${err.stackTrace}');
    
    AppLogger.networkError(
      method: err.requestOptions.method,
      url: fullUrl,
      statusCode: err.response?.statusCode ?? 0,
      headers: err.response?.headers.map,
      error: err.message,
      responseData: err.response?.data,
      duration: duration,
    );
    
    handler.next(err);
  }
}

/// Token refresh interceptor - handles 401 errors by refreshing token
class _TokenRefreshInterceptor extends Interceptor {
  final DioClient _client;
  // Track requests that are already being retried to prevent infinite loops
  final Set<String> _retryingRequests = {};

  _TokenRefreshInterceptor(this._client);

  String _getRequestKey(RequestOptions options) {
    return '${options.method}_${options.path}_${options.hashCode}';
  }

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
    
    // Prevent infinite retry loops - if we're already retrying this request, stop
    final requestKey = _getRequestKey(err.requestOptions);
    if (_retryingRequests.contains(requestKey)) {
      AppLogger.warning('Already retrying this request, preventing infinite loop: $path');
      _retryingRequests.remove(requestKey);
      await _client.onUnauthorized?.call();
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
    
    // Mark this request as being retried
    _retryingRequests.add(requestKey);
    
    try {
      // Try to refresh the token
      final newToken = await tokenManager.handleUnauthorized();
      
      if (newToken == null) {
        // Refresh failed, trigger logout
        AppLogger.warning('Token refresh failed, triggering logout');
        _retryingRequests.remove(requestKey);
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
        
        final response = await _client.retryRequest(options);
        _retryingRequests.remove(requestKey);
        handler.resolve(response);
      } catch (e) {
        AppLogger.error('Failed to retry request after token refresh', e);
        _retryingRequests.remove(requestKey);
        handler.next(err);
      }
    } catch (e) {
      AppLogger.error('Error during token refresh', e);
      _retryingRequests.remove(requestKey);
      await _client.onUnauthorized?.call();
      handler.next(err);
    }
  }
}
