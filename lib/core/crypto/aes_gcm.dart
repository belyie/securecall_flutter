import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';

/// AES-256-GCM encryption/decryption
class AesGcm256 {
  static const keySize = 32;
  static const nonceSize = 12;
  static const tagSize = 16;

  static final _algorithm = AesGcm.with256bits();

  /// Encrypt data using AES-256-GCM
  /// Returns a map with 'ciphertext' and 'nonce'
  static Future<Map<String, Uint8List>> encrypt(
    Uint8List key,
    Uint8List plaintext, {
    Uint8List? additionalData,
  }) async {
    if (key.length != keySize) {
      throw ArgumentError('Key must be $keySize bytes');
    }

    final secretKey = SecretKey(key);
    
    final secretBox = await _algorithm.encrypt(
      plaintext,
      secretKey: secretKey,
      aad: additionalData ?? Uint8List(0),
    );

    // Combine ciphertext and MAC
    final ciphertext = Uint8List.fromList([
      ...secretBox.cipherText,
      ...secretBox.mac.bytes,
    ]);

    return {
      'ciphertext': ciphertext,
      'nonce': Uint8List.fromList(secretBox.nonce),
    };
  }

  /// Encrypt with a specific nonce (use with caution!)
  static Future<Uint8List> encryptWithNonce(
    Uint8List key,
    Uint8List plaintext,
    Uint8List nonce, {
    Uint8List? additionalData,
  }) async {
    if (key.length != keySize) {
      throw ArgumentError('Key must be $keySize bytes');
    }
    if (nonce.length != nonceSize) {
      throw ArgumentError('Nonce must be $nonceSize bytes');
    }

    final secretKey = SecretKey(key);
    
    final secretBox = await _algorithm.encrypt(
      plaintext,
      secretKey: secretKey,
      nonce: nonce,
      aad: additionalData ?? Uint8List(0),
    );

    // Combine ciphertext and MAC
    return Uint8List.fromList([
      ...secretBox.cipherText,
      ...secretBox.mac.bytes,
    ]);
  }

  /// Decrypt data using AES-256-GCM
  static Future<Uint8List> decrypt(
    Uint8List key,
    Uint8List ciphertext,
    Uint8List nonce, {
    Uint8List? additionalData,
  }) async {
    if (key.length != keySize) {
      throw ArgumentError('Key must be $keySize bytes');
    }
    if (nonce.length != nonceSize) {
      throw ArgumentError('Nonce must be $nonceSize bytes');
    }
    if (ciphertext.length < tagSize) {
      throw ArgumentError('Ciphertext too short');
    }

    final secretKey = SecretKey(key);

    // Split ciphertext and MAC
    final actualCiphertext = ciphertext.sublist(0, ciphertext.length - tagSize);
    final mac = Mac(ciphertext.sublist(ciphertext.length - tagSize));

    final secretBox = SecretBox(
      actualCiphertext,
      nonce: nonce,
      mac: mac,
    );

    try {
      final plaintext = await _algorithm.decrypt(
        secretBox,
        secretKey: secretKey,
        aad: additionalData ?? Uint8List(0),
      );
      return Uint8List.fromList(plaintext);
    } catch (e) {
      throw Exception('Decryption failed: authentication error');
    }
  }

  /// Generate a random key
  static Future<Uint8List> generateKey() async {
    final secretKey = await _algorithm.newSecretKey();
    final bytes = await secretKey.extractBytes();
    return Uint8List.fromList(bytes);
  }

  /// Generate a random nonce
  static Uint8List generateNonce() {
    final nonce = _algorithm.newNonce();
    return Uint8List.fromList(nonce);
  }
}
