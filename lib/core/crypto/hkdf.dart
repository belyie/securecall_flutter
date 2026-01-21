import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';

/// HKDF-SHA256 key derivation
class HkdfSha256 {
  static final _hkdf = Hkdf(
    hmac: Hmac.sha256(),
    outputLength: 32,
  );

  /// Derive a key using HKDF-SHA256
  static Future<Uint8List> deriveKey(
    Uint8List inputKeyMaterial, {
    Uint8List? salt,
    Uint8List? info,
    int length = 32,
  }) async {
    final secretKey = SecretKey(inputKeyMaterial);
    
    final derivedKey = await _hkdf.deriveKey(
      secretKey: secretKey,
      nonce: salt ?? Uint8List(32), // Zero salt if not provided
      info: info ?? Uint8List(0),
    );
    
    final bytes = await derivedKey.extractBytes();
    
    // If requested length is different, derive again with correct output length
    if (length != 32) {
      final hkdf = Hkdf(
        hmac: Hmac.sha256(),
        outputLength: length,
      );
      final key = await hkdf.deriveKey(
        secretKey: SecretKey(inputKeyMaterial),
        nonce: salt ?? Uint8List(32),
        info: info ?? Uint8List(0),
      );
      final keyBytes = await key.extractBytes();
      return Uint8List.fromList(keyBytes);
    }
    
    return Uint8List.fromList(bytes);
  }

  /// Derive multiple keys from a single secret
  static Future<List<Uint8List>> deriveKeys(
    Uint8List inputKeyMaterial, {
    Uint8List? salt,
    Uint8List? info,
    required List<int> lengths,
  }) async {
    final totalLength = lengths.fold<int>(0, (sum, len) => sum + len);
    
    final hkdf = Hkdf(
      hmac: Hmac.sha256(),
      outputLength: totalLength,
    );
    
    final derivedKey = await hkdf.deriveKey(
      secretKey: SecretKey(inputKeyMaterial),
      nonce: salt ?? Uint8List(32),
      info: info ?? Uint8List(0),
    );
    
    final allBytes = await derivedKey.extractBytes();
    
    // Split into individual keys
    final keys = <Uint8List>[];
    var offset = 0;
    for (final length in lengths) {
      keys.add(Uint8List.fromList(allBytes.sublist(offset, offset + length)));
      offset += length;
    }
    
    return keys;
  }

  /// Derive session keys (root key, chain key, message key)
  static Future<({Uint8List rootKey, Uint8List chainKey, Uint8List messageKey})> deriveSessionKeys(
    Uint8List sharedSecret, {
    Uint8List? salt,
    String info = 'session',
  }) async {
    final infoBytes = Uint8List.fromList('SecureCall-$info'.codeUnits);
    final keys = await deriveKeys(
      sharedSecret,
      salt: salt,
      info: infoBytes,
      lengths: [32, 32, 32],
    );
    
    return (
      rootKey: keys[0],
      chainKey: keys[1],
      messageKey: keys[2],
    );
  }

  /// Derive root key for ratchet step
  static Future<({Uint8List rootKey, Uint8List chainKey})> deriveRootKey(
    Uint8List rootKey,
    Uint8List dhOutput,
  ) async {
    final keys = await deriveKeys(
      dhOutput,
      salt: rootKey,
      info: Uint8List.fromList('SecureCall-RootRatchet'.codeUnits),
      lengths: [32, 32],
    );
    
    return (
      rootKey: keys[0],
      chainKey: keys[1],
    );
  }

  /// Derive chain key and message key
  static Future<({Uint8List chainKey, Uint8List messageKey})> deriveChainKey(
    Uint8List chainKey,
  ) async {
    final newChainKey = await deriveKey(
      chainKey,
      info: Uint8List.fromList('SecureCall-ChainKey'.codeUnits),
    );
    
    final messageKey = await deriveKey(
      chainKey,
      info: Uint8List.fromList('SecureCall-MessageKey'.codeUnits),
    );
    
    return (
      chainKey: newChainKey,
      messageKey: messageKey,
    );
  }
}
