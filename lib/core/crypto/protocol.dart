import 'dart:typed_data';
import 'package:securecall_flutter/core/crypto/keys.dart';
import 'package:securecall_flutter/core/crypto/hkdf.dart';
import 'package:securecall_flutter/core/crypto/double_ratchet.dart';

/// Pre-key bundle from the server
class PreKeyBundle {
  final Uint8List identityKey;
  final Uint8List signedPreKey;
  final int signedPreKeyId;
  final Uint8List signedPreKeySignature;
  final Uint8List? oneTimePreKey;
  final int? oneTimePreKeyId;

  PreKeyBundle({
    required this.identityKey,
    required this.signedPreKey,
    required this.signedPreKeyId,
    required this.signedPreKeySignature,
    this.oneTimePreKey,
    this.oneTimePreKeyId,
  });

  factory PreKeyBundle.fromJson(Map<String, dynamic> json) {
    return PreKeyBundle(
      identityKey: Uint8List.fromList(List<int>.from(json['identity_key'])),
      signedPreKey: Uint8List.fromList(List<int>.from(json['pre_key'])),
      signedPreKeyId: json['pre_key_id'] as int,
      signedPreKeySignature: Uint8List.fromList(List<int>.from(json['pre_key_signature'])),
      oneTimePreKey: json['one_time_pre_key'] != null
          ? Uint8List.fromList(List<int>.from(json['one_time_pre_key']))
          : null,
      oneTimePreKeyId: json['one_time_key_id'] as int?,
    );
  }
}

/// Key exchange message sent by initiator
class KeyExchangeMessage {
  final int protocolVersion;
  final Uint8List senderIdentityKey;
  final Uint8List senderIdentityDHKey;
  final Uint8List ephemeralKey;
  final int usedOneTimePreKeyId;

  KeyExchangeMessage({
    required this.protocolVersion,
    required this.senderIdentityKey,
    required this.senderIdentityDHKey,
    required this.ephemeralKey,
    required this.usedOneTimePreKeyId,
  });

  Map<String, dynamic> toJson() => {
    'protocol_version': protocolVersion,
    'sender_identity_key': senderIdentityKey.toList(),
    'sender_identity_dh_key': senderIdentityDHKey.toList(),
    'ephemeral_key': ephemeralKey.toList(),
    'used_one_time_pre_key_id': usedOneTimePreKeyId,
  };

  factory KeyExchangeMessage.fromJson(Map<String, dynamic> json) {
    return KeyExchangeMessage(
      protocolVersion: json['protocol_version'] as int,
      senderIdentityKey: Uint8List.fromList(List<int>.from(json['sender_identity_key'])),
      senderIdentityDHKey: Uint8List.fromList(List<int>.from(json['sender_identity_dh_key'])),
      ephemeralKey: Uint8List.fromList(List<int>.from(json['ephemeral_key'])),
      usedOneTimePreKeyId: json['used_one_time_pre_key_id'] as int,
    );
  }
}

/// SecureCall Protocol - X3DH + Double Ratchet
class SecureCallProtocol {
  static const protocolVersion = 1;

  /// Perform X3DH as initiator (Alice)
  static Future<({Uint8List sharedSecret, Uint8List ephemeralPublicKey})> x3dhInitiate(
    IdentityKeyPair localIdentity,
    PreKeyBundle peerBundle,
  ) async {
    // Verify pre-key signature
    final isValid = await Ed25519KeyPair.verifyWithPublicKey(
      peerBundle.identityKey,
      peerBundle.signedPreKey,
      peerBundle.signedPreKeySignature,
    );
    if (!isValid) {
      throw Exception('Pre-key signature verification failed');
    }

    // Generate ephemeral key pair
    final ephemeralKey = await X25519KeyPair.generate();

    // DH1 = DH(IK_A, SPK_B)
    final dh1 = await localIdentity.dhKey.computeSharedSecret(peerBundle.signedPreKey);

    // DH2 = DH(EK_A, SPK_B)
    final dh2 = await ephemeralKey.computeSharedSecret(peerBundle.signedPreKey);

    // Combine DH outputs
    var dhCombined = Uint8List.fromList([...dh1, ...dh2]);

    // DH3 = DH(EK_A, OPK_B) if available
    if (peerBundle.oneTimePreKey != null) {
      final dh3 = await ephemeralKey.computeSharedSecret(peerBundle.oneTimePreKey!);
      dhCombined = Uint8List.fromList([...dhCombined, ...dh3]);
    }

    // Derive shared secret using HKDF
    final sharedSecret = await HkdfSha256.deriveKey(
      dhCombined,
      salt: Uint8List(32), // Zero salt
      info: Uint8List.fromList('SecureCall-X3DH'.codeUnits),
    );

    return (
      sharedSecret: sharedSecret,
      ephemeralPublicKey: await ephemeralKey.getPublicKeyBytes(),
    );
  }

  /// Perform X3DH as responder (Bob)
  static Future<Uint8List> x3dhRespond(
    IdentityKeyPair localIdentity,
    SignedPreKey signedPreKey,
    OneTimePreKey? oneTimePreKey,
    Uint8List peerIdentityDHKey,
    Uint8List peerEphemeralKey,
  ) async {
    // DH1 = DH(SPK_B, IK_A_DH)
    final dh1 = await signedPreKey.keyPair.computeSharedSecret(peerIdentityDHKey);

    // DH2 = DH(SPK_B, EK_A)
    final dh2 = await signedPreKey.keyPair.computeSharedSecret(peerEphemeralKey);

    // Combine DH outputs
    var dhCombined = Uint8List.fromList([...dh1, ...dh2]);

    // DH3 = DH(OPK_B, EK_A) if used
    if (oneTimePreKey != null) {
      final dh3 = await oneTimePreKey.keyPair.computeSharedSecret(peerEphemeralKey);
      dhCombined = Uint8List.fromList([...dhCombined, ...dh3]);
    }

    // Derive shared secret using HKDF
    final sharedSecret = await HkdfSha256.deriveKey(
      dhCombined,
      salt: Uint8List(32),
      info: Uint8List.fromList('SecureCall-X3DH'.codeUnits),
    );

    return sharedSecret;
  }
}

/// Complete encrypted session
class SecureSession {
  final String peerId;
  final Uint8List peerIdentityKey;
  final DoubleRatchet ratchet;
  final Uint8List sessionId;

  SecureSession._({
    required this.peerId,
    required this.peerIdentityKey,
    required this.ratchet,
    required this.sessionId,
  });

  /// Create session as initiator
  static Future<({SecureSession session, KeyExchangeMessage keyExchange})> createAsInitiator(
    IdentityKeyPair localIdentity,
    String peerId,
    PreKeyBundle peerBundle,
  ) async {
    // Perform X3DH
    final x3dhResult = await SecureCallProtocol.x3dhInitiate(localIdentity, peerBundle);

    // Initialize Double Ratchet
    final ratchet = DoubleRatchet();
    await ratchet.initializeAsAlice(x3dhResult.sharedSecret, peerBundle.signedPreKey);

    // Create session ID
    final localPublicKey = await localIdentity.getSigningPublicKey();
    final sessionId = await _deriveSessionId(localPublicKey, peerBundle.identityKey);

    final session = SecureSession._(
      peerId: peerId,
      peerIdentityKey: peerBundle.identityKey,
      ratchet: ratchet,
      sessionId: sessionId,
    );

    final keyExchange = KeyExchangeMessage(
      protocolVersion: SecureCallProtocol.protocolVersion,
      senderIdentityKey: localPublicKey,
      senderIdentityDHKey: await localIdentity.getDHPublicKey(),
      ephemeralKey: x3dhResult.ephemeralPublicKey,
      usedOneTimePreKeyId: peerBundle.oneTimePreKeyId ?? 0,
    );

    return (session: session, keyExchange: keyExchange);
  }

  /// Create session as responder
  static Future<SecureSession> createAsResponder(
    IdentityKeyPair localIdentity,
    SignedPreKey signedPreKey,
    OneTimePreKey? oneTimePreKey,
    String peerId,
    KeyExchangeMessage keyExchange,
  ) async {
    // Perform X3DH
    final sharedSecret = await SecureCallProtocol.x3dhRespond(
      localIdentity,
      signedPreKey,
      oneTimePreKey,
      keyExchange.senderIdentityDHKey,
      keyExchange.ephemeralKey,
    );

    // Initialize Double Ratchet
    final ratchet = DoubleRatchet();
    await ratchet.initializeAsBob(sharedSecret, signedPreKey.keyPair);

    // Create session ID
    final localPublicKey = await localIdentity.getSigningPublicKey();
    final sessionId = await _deriveSessionId(keyExchange.senderIdentityKey, localPublicKey);

    return SecureSession._(
      peerId: peerId,
      peerIdentityKey: keyExchange.senderIdentityKey,
      ratchet: ratchet,
      sessionId: sessionId,
    );
  }

  /// Encrypt a message
  Future<({MessageHeader header, Uint8List ciphertext})> encrypt(Uint8List plaintext) {
    return ratchet.encrypt(plaintext);
  }

  /// Decrypt a message
  Future<Uint8List> decrypt(MessageHeader header, Uint8List ciphertext) {
    return ratchet.decrypt(header, ciphertext);
  }

  /// Export session state for storage
  Future<Map<String, dynamic>> export() async {
    return {
      'peer_id': peerId,
      'peer_identity_key': peerIdentityKey.toList(),
      'session_id': sessionId.toList(),
      'ratchet': await ratchet.export(),
    };
  }

  /// Import session from stored state
  static Future<SecureSession> import(Map<String, dynamic> state) async {
    final ratchet = DoubleRatchet();
    await ratchet.import(state['ratchet'] as Map<String, dynamic>);

    return SecureSession._(
      peerId: state['peer_id'] as String,
      peerIdentityKey: Uint8List.fromList(List<int>.from(state['peer_identity_key'])),
      ratchet: ratchet,
      sessionId: Uint8List.fromList(List<int>.from(state['session_id'])),
    );
  }

  static Future<Uint8List> _deriveSessionId(Uint8List key1, Uint8List key2) async {
    // Combine keys in deterministic order
    Uint8List combined;
    if (_bytesLess(key1, key2)) {
      combined = Uint8List.fromList([...key1, ...key2]);
    } else {
      combined = Uint8List.fromList([...key2, ...key1]);
    }

    return HkdfSha256.deriveKey(
      combined,
      info: Uint8List.fromList('SecureCall-SessionID'.codeUnits),
    );
  }

  static bool _bytesLess(Uint8List a, Uint8List b) {
    final minLen = a.length < b.length ? a.length : b.length;
    for (var i = 0; i < minLen; i++) {
      if (a[i] < b[i]) return true;
      if (a[i] > b[i]) return false;
    }
    return a.length < b.length;
  }
}
