import 'dart:convert';

import '../crypto/keys.dart';
import '../utils/logger.dart';
import '../../data/datasources/remote/keys_remote_datasource.dart';
import '../../data/datasources/local/secure_storage_service.dart';

/// Uploads user's prekey bundle to server so others can fetch keys for E2E encryption.
/// Must be called after login so recipient can receive voice/media messages.
class KeysUploadService {
  final KeysRemoteDataSource _keysDataSource;
  final SecureStorageService _secureStorage;

  KeysUploadService(this._keysDataSource, this._secureStorage);

  static const _signedPreKeyId = 1;
  static const _oneTimePreKeyStartId = 100;
  static const _oneTimePreKeyCount = 5;

  /// Ensure keys exist and upload to server. Call on login/auth check.
  Future<void> ensureKeysUploaded() async {
    try {
      final identityKeyPair = await IdentityKeyPair.generate();
      final signedPreKey = await SignedPreKey.generate(
        identityKeyPair.signingKey,
        _signedPreKeyId,
      );
      final oneTimeKeys = await OneTimePreKey.generateBatch(
        _oneTimePreKeyStartId,
        _oneTimePreKeyCount,
      );

      final identityPublicKey = await identityKeyPair.getDHPublicKey();
      final identityPrivateKey = await identityKeyPair.dhKey.getPrivateKeyBytes();
      final signedPreKeyPublic = await signedPreKey.getPublicKeyBytes();
      final signedPreKeyPrivate = await signedPreKey.keyPair.getPrivateKeyBytes();

      await _secureStorage.saveIdentityKeyPair(
        publicKey: identityPublicKey,
        privateKey: identityPrivateKey,
      );
      await _secureStorage.savePreKeyPair(
        keyId: _signedPreKeyId,
        publicKey: signedPreKeyPublic,
        privateKey: signedPreKeyPrivate,
      );

      final bundle = {
        'identity_public_key': base64Encode(identityPublicKey),
        'identity_private_key_encrypted': base64Encode(identityPrivateKey),
        'prekey_public_key': base64Encode(signedPreKeyPublic),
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
