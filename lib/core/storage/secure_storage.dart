import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorage {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  // Token management
  static const _tokenKey = 'auth_token';
  static const _refreshTokenKey = 'refresh_token';
  static const _userIdKey = 'user_id';

  // Crypto keys
  static const _identityKeyPrefix = 'identity_key_';
  static const _preKeyPrefix = 'pre_key_';
  static const _sessionPrefix = 'session_';

  // Auth tokens
  static Future<void> saveToken(String token) async {
    await _storage.write(key: _tokenKey, value: token);
  }

  static Future<String?> getToken() async {
    return await _storage.read(key: _tokenKey);
  }

  static Future<void> saveRefreshToken(String token) async {
    await _storage.write(key: _refreshTokenKey, value: token);
  }

  static Future<String?> getRefreshToken() async {
    return await _storage.read(key: _refreshTokenKey);
  }

  static Future<void> saveUserId(String userId) async {
    await _storage.write(key: _userIdKey, value: userId);
  }

  static Future<String?> getUserId() async {
    return await _storage.read(key: _userIdKey);
  }

  // Identity key pair
  static Future<void> saveIdentityKeyPair({
    required Uint8List publicKey,
    required Uint8List privateKey,
  }) async {
    await _storage.write(
      key: '${_identityKeyPrefix}public',
      value: base64Encode(publicKey),
    );
    await _storage.write(
      key: '${_identityKeyPrefix}private',
      value: base64Encode(privateKey),
    );
  }

  static Future<Map<String, Uint8List>?> getIdentityKeyPair() async {
    final publicStr = await _storage.read(key: '${_identityKeyPrefix}public');
    final privateStr = await _storage.read(key: '${_identityKeyPrefix}private');

    if (publicStr == null || privateStr == null) return null;

    return {
      'public': base64Decode(publicStr),
      'private': base64Decode(privateStr),
    };
  }

  // Pre-key pair
  static Future<void> savePreKeyPair({
    required int keyId,
    required Uint8List publicKey,
    required Uint8List privateKey,
  }) async {
    await _storage.write(
      key: '${_preKeyPrefix}${keyId}_public',
      value: base64Encode(publicKey),
    );
    await _storage.write(
      key: '${_preKeyPrefix}${keyId}_private',
      value: base64Encode(privateKey),
    );
  }

  static Future<Map<String, Uint8List>?> getPreKeyPair(int keyId) async {
    final publicStr = await _storage.read(key: '${_preKeyPrefix}${keyId}_public');
    final privateStr = await _storage.read(key: '${_preKeyPrefix}${keyId}_private');

    if (publicStr == null || privateStr == null) return null;

    return {
      'public': base64Decode(publicStr),
      'private': base64Decode(privateStr),
    };
  }

  // Session state (for Double Ratchet)
  static Future<void> saveSessionState(String peerId, Map<String, dynamic> state) async {
    await _storage.write(
      key: '$_sessionPrefix$peerId',
      value: jsonEncode(state),
    );
  }

  static Future<Map<String, dynamic>?> getSessionState(String peerId) async {
    final stateStr = await _storage.read(key: '$_sessionPrefix$peerId');
    if (stateStr == null) return null;
    return jsonDecode(stateStr) as Map<String, dynamic>;
  }

  static Future<void> deleteSessionState(String peerId) async {
    await _storage.delete(key: '$_sessionPrefix$peerId');
  }

  // Clear all
  static Future<void> clearAll() async {
    await _storage.deleteAll();
  }

  // Clear auth only (keep crypto keys)
  static Future<void> clearAuth() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _refreshTokenKey);
    await _storage.delete(key: _userIdKey);
  }
}
