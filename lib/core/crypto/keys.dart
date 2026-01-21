import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';

/// X25519 key pair for Diffie-Hellman key exchange
class X25519KeyPair {
  final SimpleKeyPair keyPair;

  X25519KeyPair._(this.keyPair);

  /// Generate a new X25519 key pair
  static Future<X25519KeyPair> generate() async {
    final algorithm = X25519();
    final keyPair = await algorithm.newKeyPair();
    return X25519KeyPair._(keyPair);
  }

  /// Create from existing private key bytes
  static Future<X25519KeyPair> fromPrivateKey(Uint8List privateKeyBytes) async {
    final algorithm = X25519();
    final keyPair = await algorithm.newKeyPairFromSeed(privateKeyBytes);
    return X25519KeyPair._(keyPair);
  }

  /// Get public key bytes
  Future<Uint8List> getPublicKeyBytes() async {
    final publicKey = await keyPair.extractPublicKey();
    return Uint8List.fromList(publicKey.bytes);
  }

  /// Get private key bytes
  Future<Uint8List> getPrivateKeyBytes() async {
    final privateKey = await keyPair.extractPrivateKeyBytes();
    return Uint8List.fromList(privateKey);
  }

  /// Compute shared secret with peer's public key
  Future<Uint8List> computeSharedSecret(Uint8List peerPublicKeyBytes) async {
    final algorithm = X25519();
    final peerPublicKey = SimplePublicKey(peerPublicKeyBytes, type: KeyPairType.x25519);
    
    final sharedSecret = await algorithm.sharedSecretKey(
      keyPair: keyPair,
      remotePublicKey: peerPublicKey,
    );
    
    final bytes = await sharedSecret.extractBytes();
    return Uint8List.fromList(bytes);
  }
}

/// Ed25519 key pair for digital signatures
class Ed25519KeyPair {
  final SimpleKeyPair keyPair;

  Ed25519KeyPair._(this.keyPair);

  /// Generate a new Ed25519 key pair
  static Future<Ed25519KeyPair> generate() async {
    final algorithm = Ed25519();
    final keyPair = await algorithm.newKeyPair();
    return Ed25519KeyPair._(keyPair);
  }

  /// Create from existing private key bytes
  static Future<Ed25519KeyPair> fromPrivateKey(Uint8List privateKeyBytes) async {
    final algorithm = Ed25519();
    final keyPair = await algorithm.newKeyPairFromSeed(privateKeyBytes);
    return Ed25519KeyPair._(keyPair);
  }

  /// Get public key bytes
  Future<Uint8List> getPublicKeyBytes() async {
    final publicKey = await keyPair.extractPublicKey();
    return Uint8List.fromList(publicKey.bytes);
  }

  /// Get private key bytes (seed)
  Future<Uint8List> getPrivateKeyBytes() async {
    final privateKey = await keyPair.extractPrivateKeyBytes();
    // Ed25519 private key is 64 bytes, but seed is 32 bytes
    return Uint8List.fromList(privateKey.sublist(0, 32));
  }

  /// Sign a message
  Future<Uint8List> sign(Uint8List message) async {
    final algorithm = Ed25519();
    final signature = await algorithm.sign(message, keyPair: keyPair);
    return Uint8List.fromList(signature.bytes);
  }

  /// Verify a signature
  Future<bool> verify(Uint8List message, Uint8List signature) async {
    final algorithm = Ed25519();
    final publicKey = await keyPair.extractPublicKey();
    
    final sig = Signature(
      signature,
      publicKey: publicKey,
    );
    
    return await algorithm.verify(message, signature: sig);
  }

  /// Static verify with public key bytes
  static Future<bool> verifyWithPublicKey(
    Uint8List publicKeyBytes,
    Uint8List message,
    Uint8List signatureBytes,
  ) async {
    final algorithm = Ed25519();
    final publicKey = SimplePublicKey(publicKeyBytes, type: KeyPairType.ed25519);
    
    final signature = Signature(
      signatureBytes,
      publicKey: publicKey,
    );
    
    return await algorithm.verify(message, signature: signature);
  }
}

/// Identity key pair containing both signing (Ed25519) and DH (X25519) keys
class IdentityKeyPair {
  final Ed25519KeyPair signingKey;
  final X25519KeyPair dhKey;

  IdentityKeyPair._({
    required this.signingKey,
    required this.dhKey,
  });

  /// Generate a new identity key pair
  static Future<IdentityKeyPair> generate() async {
    final signingKey = await Ed25519KeyPair.generate();
    final dhKey = await X25519KeyPair.generate();
    
    return IdentityKeyPair._(
      signingKey: signingKey,
      dhKey: dhKey,
    );
  }

  /// Get signing public key bytes
  Future<Uint8List> getSigningPublicKey() => signingKey.getPublicKeyBytes();

  /// Get DH public key bytes
  Future<Uint8List> getDHPublicKey() => dhKey.getPublicKeyBytes();
}

/// Signed pre-key
class SignedPreKey {
  final X25519KeyPair keyPair;
  final int keyId;
  final Uint8List signature;

  SignedPreKey._({
    required this.keyPair,
    required this.keyId,
    required this.signature,
  });

  /// Generate a new signed pre-key
  static Future<SignedPreKey> generate(Ed25519KeyPair identityKey, int keyId) async {
    final keyPair = await X25519KeyPair.generate();
    final publicKey = await keyPair.getPublicKeyBytes();
    final signature = await identityKey.sign(publicKey);
    
    return SignedPreKey._(
      keyPair: keyPair,
      keyId: keyId,
      signature: signature,
    );
  }

  Future<Uint8List> getPublicKeyBytes() => keyPair.getPublicKeyBytes();
}

/// One-time pre-key
class OneTimePreKey {
  final X25519KeyPair keyPair;
  final int keyId;

  OneTimePreKey._({
    required this.keyPair,
    required this.keyId,
  });

  /// Generate a new one-time pre-key
  static Future<OneTimePreKey> generate(int keyId) async {
    final keyPair = await X25519KeyPair.generate();
    return OneTimePreKey._(keyPair: keyPair, keyId: keyId);
  }

  /// Generate multiple one-time pre-keys
  static Future<List<OneTimePreKey>> generateBatch(int startId, int count) async {
    final keys = <OneTimePreKey>[];
    for (var i = 0; i < count; i++) {
      keys.add(await generate(startId + i));
    }
    return keys;
  }

  Future<Uint8List> getPublicKeyBytes() => keyPair.getPublicKeyBytes();
}
