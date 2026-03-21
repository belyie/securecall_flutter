import 'dart:convert';
import 'dart:typed_data';

import 'package:securecall_flutter/core/crypto/aes_gcm.dart';
import 'package:securecall_flutter/core/crypto/hkdf.dart';
import 'package:securecall_flutter/core/crypto/keys.dart';

/// E2E encryption for media files.
/// Encrypts file with AES-256-GCM, wraps content key with recipient's X25519 public key.
class MediaEncryption {
  static const _mediaKeyWrapInfo = 'SecureCall-MediaKeyWrap';

  /// Encrypted blob layout: ephemeralPub(32) + wrapNonce(12) + wrappedKey
  static const _ephemeralPubSize = 32;
  static const _wrapNonceSize = 12;

  /// Decrypt media as recipient using our X25519 private key.
  /// [encryptedBytes] - AES-GCM ciphertext
  /// [encryptionKeyEncrypted] - base64: ephemeralPub + wrapNonce + wrappedContentKey
  /// [encryptionIv] - base64: content nonce (12 bytes)
  /// [recipientPrivateKey] - our X25519 private key (matches the public key sender used)
  static Future<Uint8List> decryptAsRecipient(
    Uint8List encryptedBytes,
    String encryptionKeyEncrypted,
    String encryptionIv,
    Uint8List recipientPrivateKey,
  ) async {
    final blob = base64.decode(encryptionKeyEncrypted);
    if (blob.length < _ephemeralPubSize + _wrapNonceSize) {
      throw ArgumentError('Invalid encryption_key_encrypted blob');
    }
    final ephemeralPub = blob.sublist(0, _ephemeralPubSize);
    final wrapNonce = blob.sublist(_ephemeralPubSize, _ephemeralPubSize + _wrapNonceSize);
    final wrappedKey = blob.sublist(_ephemeralPubSize + _wrapNonceSize);
    final contentIv = base64.decode(encryptionIv);

    final keyPair = await X25519KeyPair.fromPrivateKey(recipientPrivateKey);
    final sharedSecret = await keyPair.computeSharedSecret(ephemeralPub);
    final wrapKey = await HkdfSha256.deriveKey(
      sharedSecret,
      info: Uint8List.fromList(_mediaKeyWrapInfo.codeUnits),
    );
    final contentKey = await AesGcm256.decrypt(wrapKey, wrappedKey, wrapNonce);
    return AesGcm256.decrypt(contentKey, encryptedBytes, contentIv);
  }

  /// Encrypt file bytes for recipient.
  /// Returns (encryptedBytes, encryptionKeyEncryptedBase64, encryptionIvBase64).
  static Future<({Uint8List encryptedBytes, String encryptionKeyEncrypted, String encryptionIv})>
      encryptForRecipient(Uint8List plaintext, Uint8List recipientPublicKey) async {
    final contentKey = await AesGcm256.generateKey();
    final contentIv = AesGcm256.generateNonce();
    final encrypted = await AesGcm256.encryptWithNonce(contentKey, plaintext, contentIv);

    final ephemeral = await X25519KeyPair.generate();
    final sharedSecret = await ephemeral.computeSharedSecret(recipientPublicKey);
    final wrapKey = await HkdfSha256.deriveKey(
      sharedSecret,
      info: Uint8List.fromList(_mediaKeyWrapInfo.codeUnits),
    );
    final wrapNonce = AesGcm256.generateNonce();
    final wrappedKey = await AesGcm256.encryptWithNonce(wrapKey, contentKey, wrapNonce);

    final ephemeralPub = await ephemeral.getPublicKeyBytes();
    final encryptionKeyEncryptedBytes = Uint8List.fromList([
      ...ephemeralPub,
      ...wrapNonce,
      ...wrappedKey,
    ]);

    return (
      encryptedBytes: encrypted,
      encryptionKeyEncrypted: _base64Encode(encryptionKeyEncryptedBytes),
      encryptionIv: _base64Encode(contentIv),
    );
  }

  static String _base64Encode(Uint8List bytes) =>
      base64Encode(bytes);
}
