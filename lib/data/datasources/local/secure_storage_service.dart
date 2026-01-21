import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../../core/constants/app_constants.dart';

/// Secure storage service interface
abstract class SecureStorageService {
  Future<void> saveToken(String token);
  Future<String?> getToken();
  Future<void> saveRefreshToken(String token);
  Future<String?> getRefreshToken();
  Future<void> saveUserId(String userId);
  Future<String?> getUserId();
  Future<void> clearAuth();
  Future<void> clearAll();
  
  // Crypto keys
  Future<void> saveIdentityKeyPair({
    required Uint8List publicKey,
    required Uint8List privateKey,
  });
  Future<Map<String, Uint8List>?> getIdentityKeyPair();
  
  Future<void> savePreKeyPair({
    required int keyId,
    required Uint8List publicKey,
    required Uint8List privateKey,
  });
  Future<Map<String, Uint8List>?> getPreKeyPair(int keyId);
  
  Future<void> saveSessionState(String peerId, Map<String, dynamic> state);
  Future<Map<String, dynamic>?> getSessionState(String peerId);
  Future<void> deleteSessionState(String peerId);
}

/// Secure storage service implementation
class SecureStorageServiceImpl implements SecureStorageService {
  final FlutterSecureStorage _storage;

  SecureStorageServiceImpl()
      : _storage = const FlutterSecureStorage(
          aOptions: AndroidOptions(encryptedSharedPreferences: true),
          iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
        );

  @override
  Future<void> saveToken(String token) async {
    await _storage.write(key: AppConstants.tokenKey, value: token);
  }

  @override
  Future<String?> getToken() async {
    return await _storage.read(key: AppConstants.tokenKey);
  }

  @override
  Future<void> saveRefreshToken(String token) async {
    await _storage.write(key: AppConstants.refreshTokenKey, value: token);
  }

  @override
  Future<String?> getRefreshToken() async {
    return await _storage.read(key: AppConstants.refreshTokenKey);
  }

  @override
  Future<void> saveUserId(String userId) async {
    await _storage.write(key: AppConstants.userIdKey, value: userId);
  }

  @override
  Future<String?> getUserId() async {
    return await _storage.read(key: AppConstants.userIdKey);
  }

  @override
  Future<void> clearAuth() async {
    await _storage.delete(key: AppConstants.tokenKey);
    await _storage.delete(key: AppConstants.refreshTokenKey);
    await _storage.delete(key: AppConstants.userIdKey);
  }

  @override
  Future<void> clearAll() async {
    await _storage.deleteAll();
  }

  @override
  Future<void> saveIdentityKeyPair({
    required Uint8List publicKey,
    required Uint8List privateKey,
  }) async {
    await _storage.write(
      key: '${AppConstants.identityKeyPrefix}public',
      value: base64Encode(publicKey),
    );
    await _storage.write(
      key: '${AppConstants.identityKeyPrefix}private',
      value: base64Encode(privateKey),
    );
  }

  @override
  Future<Map<String, Uint8List>?> getIdentityKeyPair() async {
    final publicStr = await _storage.read(key: '${AppConstants.identityKeyPrefix}public');
    final privateStr = await _storage.read(key: '${AppConstants.identityKeyPrefix}private');

    if (publicStr == null || privateStr == null) return null;

    return {
      'public': base64Decode(publicStr),
      'private': base64Decode(privateStr),
    };
  }

  @override
  Future<void> savePreKeyPair({
    required int keyId,
    required Uint8List publicKey,
    required Uint8List privateKey,
  }) async {
    await _storage.write(
      key: '${AppConstants.preKeyPrefix}${keyId}_public',
      value: base64Encode(publicKey),
    );
    await _storage.write(
      key: '${AppConstants.preKeyPrefix}${keyId}_private',
      value: base64Encode(privateKey),
    );
  }

  @override
  Future<Map<String, Uint8List>?> getPreKeyPair(int keyId) async {
    final publicStr = await _storage.read(key: '${AppConstants.preKeyPrefix}${keyId}_public');
    final privateStr = await _storage.read(key: '${AppConstants.preKeyPrefix}${keyId}_private');

    if (publicStr == null || privateStr == null) return null;

    return {
      'public': base64Decode(publicStr),
      'private': base64Decode(privateStr),
    };
  }

  @override
  Future<void> saveSessionState(String peerId, Map<String, dynamic> state) async {
    await _storage.write(
      key: '${AppConstants.sessionPrefix}$peerId',
      value: jsonEncode(state),
    );
  }

  @override
  Future<Map<String, dynamic>?> getSessionState(String peerId) async {
    final stateStr = await _storage.read(key: '${AppConstants.sessionPrefix}$peerId');
    if (stateStr == null) return null;
    return jsonDecode(stateStr) as Map<String, dynamic>;
  }

  @override
  Future<void> deleteSessionState(String peerId) async {
    await _storage.delete(key: '${AppConstants.sessionPrefix}$peerId');
  }
}
