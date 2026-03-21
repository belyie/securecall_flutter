import 'dart:convert';

import '../crypto/keys.dart';
import '../utils/logger.dart';
import '../../data/datasources/remote/keys_remote_datasource.dart';
import '../../data/datasources/local/secure_storage_service.dart';

/// Uploads user's prekey bundle to server so others can fetch keys for E2E encryption.
/// Saves keys to SecureStorage so media decryption works when playing voice messages.
class KeysUploadService {
  final KeysRemoteDataSource _keysDataSource;
  final SecureStorageService _secureStorage;

  KeysUploadService(this._keysDataSource, this._secureStorage);

  static const _signedPreKeyId = 1;
  static const _oneTimePreKeyStartId = 100;
  static const _oneTimePreKeyCount = 5;

  /// Ensure keys exist, save locally, and upload to server. Call on login/auth check.
  /// Keys saved to SecureStorage are needed for media decryption (voice message playback).
  Future<void> ensureKeysUploaded() async {
    try {
      final hasIdentity = await _secureStorage.getIdentityKeyPair() != null;
      final hasPreKey = await _secureStorage.getPreKeyPair(_signedPreKeyId) != null;
      if (hasIdentity && hasPreKey) {
        AppLogger.debug('Keys already in storage, skipping upload');
        return;
      }

      final identityKeyPair = await IdentityKeyPair.generate();
      final signedPreKey = await SignedPreKey.generate(
        identityKeyPair.signingKey,
        _signedPreKeyId,
      );

      final identityPublicKey = await identityKeyPair.getDHPublicKey();
      final identityPrivateKey = await identityKeyPair.dhKey.getPrivateKeyBytes();
      await _secureStorage.saveIdentityKeyPair(
        publicKey: identityPublicKey,
        privateKey: identityPrivateKey,
      );
      final prekeyPublic = await signedPreKey.getPublicKeyBytes();
      final prekeyPrivate = await signedPreKey.keyPair.getPrivateKeyBytes();
      await _secureStorage.savePreKeyPair(
        keyId: _signedPreKeyId,
        publicKey: prekeyPublic,
        privateKey: prekeyPrivate,
      );
      AppLogger.debug('Saved identity and prekey to SecureStorage for media decryption');

      final oneTimeKeys = await OneTimePreKey.generateBatch(
        _oneTimePreKeyStartId,
        _oneTimePreKeyCount,
      );

      final bundle = {
        'identity_public_key': base64Encode(identityPublicKey),
        'identity_private_key_encrypted': base64Encode(identityPrivateKey),
        'prekey_public_key': base64Encode(prekeyPublic),
        'prekey_id': _signedPreKeyId,
        'prekey_signature': base64Encode(signedPreKey.signature),
        'one_time_prekeys': [
          for (var i = 0; i < oneTimeKeys.length; i++)
            {
              'public_key': base64Encode(await oneTimeKeys[i].getPublicKeyBytes()),
              'key_id': _oneTimePreKeyStartId + i,
            },
        ],
      };

      await _keysDataSource.uploadPreKeyBundle(bundle);
      AppLogger.debug('Prekey bundle uploaded successfully');
    } catch (e, st) {
      AppLogger.warning('Failed to upload prekey bundle: $e');
      AppLogger.debug('Stack: $st');
      rethrow;
    }
  }
}
