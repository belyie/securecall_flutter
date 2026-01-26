import 'dart:async';
import 'package:securecall_flutter/core/utils/logger.dart';
import 'package:securecall_flutter/data/datasources/local/secure_storage_service.dart';
import 'package:securecall_flutter/data/datasources/remote/auth_remote_datasource.dart';

/// Callback for when user needs to be logged out
typedef OnForceLogout = void Function(String reason);

/// Callback for when token is updated (to sync with DioClient)
typedef OnTokenUpdated = void Function(String token);

/// Centralized token manager for handling auth tokens
class TokenManager {
  final SecureStorageService _secureStorage;
  final AuthRemoteDataSource _authRemoteDataSource;
  
  String? _accessToken;
  String? _refreshToken;
  bool _isRefreshing = false;
  final List<Completer<String?>> _refreshQueue = [];
  
  OnForceLogout? onForceLogout;
  OnTokenUpdated? onTokenUpdated;
  
  TokenManager({
    required SecureStorageService secureStorage,
    required AuthRemoteDataSource authRemoteDataSource,
  })  : _secureStorage = secureStorage,
        _authRemoteDataSource = authRemoteDataSource;
  
  /// Get current access token
  String? get accessToken => _accessToken;
  
  /// Check if user has valid tokens
  bool get hasTokens => _accessToken != null;
  
  /// Initialize tokens from secure storage
  Future<void> initialize() async {
    _accessToken = await _secureStorage.getToken();
    _refreshToken = await _secureStorage.getRefreshToken();
    AppLogger.debug('TokenManager initialized, hasTokens: $hasTokens');
  }
  
  /// Set new tokens after login/register
  Future<void> setTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _accessToken = accessToken;
    _refreshToken = refreshToken;
    
    await _secureStorage.saveToken(accessToken);
    await _secureStorage.saveRefreshToken(refreshToken);
    
    // Notify DioClient about token update
    onTokenUpdated?.call(accessToken);
    
    AppLogger.debug('Tokens saved');
  }
  
  /// Clear all tokens (logout)
  Future<void> clearTokens() async {
    _accessToken = null;
    _refreshToken = null;
    
    await _secureStorage.clearAuth();
    AppLogger.debug('Tokens cleared');
  }
  
  /// Get a valid access token, refreshing if needed
  /// Returns null if refresh fails (user should be logged out)
  Future<String?> getValidToken() async {
    if (_accessToken != null) {
      return _accessToken;
    }
    
    // Try to refresh
    return await refreshAccessToken();
  }
  
  /// Refresh the access token using refresh token
  /// Returns new access token or null if refresh failed
  Future<String?> refreshAccessToken() async {
    if (_refreshToken == null) {
      AppLogger.warning('No refresh token available');
      _triggerForceLogout('No refresh token');
      return null;
    }
    
    // If already refreshing, wait for the result
    if (_isRefreshing) {
      AppLogger.debug('Already refreshing, waiting...');
      final completer = Completer<String?>();
      _refreshQueue.add(completer);
      return completer.future;
    }
    
    _isRefreshing = true;
    
    try {
      AppLogger.debug('Refreshing access token...');
      
      final result = await _authRemoteDataSource.refreshToken(_refreshToken!);
      
      // Save new tokens
      _accessToken = result.token;
      _refreshToken = result.refreshToken;
      
      await _secureStorage.saveToken(result.token);
      await _secureStorage.saveRefreshToken(result.refreshToken);
      
      // Notify DioClient about token update
      onTokenUpdated?.call(result.token);
      
      AppLogger.debug('Token refreshed successfully');
      
      // Notify waiting requests
      for (final completer in _refreshQueue) {
        completer.complete(_accessToken);
      }
      _refreshQueue.clear();
      
      return _accessToken;
    } catch (e) {
      AppLogger.error('Token refresh failed', e);
      
      // Notify waiting requests about failure
      for (final completer in _refreshQueue) {
        completer.complete(null);
      }
      _refreshQueue.clear();
      
      // Clear tokens and force logout
      await clearTokens();
      _triggerForceLogout('Token refresh failed');
      
      return null;
    } finally {
      _isRefreshing = false;
    }
  }
  
  /// Handle 401 error - try to refresh token
  Future<String?> handleUnauthorized() async {
    AppLogger.warning('Received 401, attempting token refresh...');
    return await refreshAccessToken();
  }
  
  void _triggerForceLogout(String reason) {
    AppLogger.warning('Force logout triggered: $reason');
    onForceLogout?.call(reason);
  }
}
