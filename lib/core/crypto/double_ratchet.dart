import 'dart:typed_data';
import 'package:securecall_flutter/core/crypto/keys.dart';
import 'package:securecall_flutter/core/crypto/aes_gcm.dart';
import 'package:securecall_flutter/core/crypto/hkdf.dart';

/// Message header for Double Ratchet
class MessageHeader {
  final Uint8List publicKey;
  final int messageNumber;
  final int previousChainLength;

  MessageHeader({
    required this.publicKey,
    required this.messageNumber,
    required this.previousChainLength,
  });

  Map<String, dynamic> toJson() => {
    'public_key': publicKey,
    'message_number': messageNumber,
    'previous_chain_length': previousChainLength,
  };

  factory MessageHeader.fromJson(Map<String, dynamic> json) => MessageHeader(
    publicKey: Uint8List.fromList(List<int>.from(json['public_key'])),
    messageNumber: json['message_number'] as int,
    previousChainLength: json['previous_chain_length'] as int,
  );
}

/// Double Ratchet algorithm implementation
class DoubleRatchet {
  X25519KeyPair? _dhSendingKey;
  Uint8List? _dhReceivingKey;
  Uint8List? _rootKey;
  Uint8List? _sendingChainKey;
  Uint8List? _receivingChainKey;
  int _sendingMessageNumber = 0;
  int _receivingMessageNumber = 0;
  int _previousChainLength = 0;
  bool _initialized = false;

  final Map<String, Uint8List> _skippedMessageKeys = {};

  bool get isInitialized => _initialized;

  /// Initialize as Alice (initiator)
  Future<void> initializeAsAlice(
    Uint8List sharedSecret,
    Uint8List bobPublicKey,
  ) async {
    _dhSendingKey = await X25519KeyPair.generate();
    _dhReceivingKey = bobPublicKey;

    // Compute initial DH output
    final dhOutput = await _dhSendingKey!.computeSharedSecret(_dhReceivingKey!);

    // Derive root key and chain key
    final derived = await HkdfSha256.deriveRootKey(sharedSecret, dhOutput);
    _rootKey = derived.rootKey;
    _sendingChainKey = derived.chainKey;

    _sendingMessageNumber = 0;
    _receivingMessageNumber = 0;
    _previousChainLength = 0;
    _initialized = true;
  }

  /// Initialize as Bob (responder)
  Future<void> initializeAsBob(
    Uint8List sharedSecret,
    X25519KeyPair preKeyPair,
  ) async {
    _dhSendingKey = preKeyPair;
    _rootKey = sharedSecret;

    _sendingMessageNumber = 0;
    _receivingMessageNumber = 0;
    _previousChainLength = 0;
    _initialized = true;
  }

  /// Encrypt a message
  Future<({MessageHeader header, Uint8List ciphertext})> encrypt(
    Uint8List plaintext,
  ) async {
    if (!_initialized) {
      throw StateError('Ratchet not initialized');
    }

    // Derive message key from chain key
    final derived = await HkdfSha256.deriveChainKey(_sendingChainKey!);
    _sendingChainKey = derived.chainKey;
    final messageKey = derived.messageKey;

    // Create header
    final header = MessageHeader(
      publicKey: await _dhSendingKey!.getPublicKeyBytes(),
      messageNumber: _sendingMessageNumber,
      previousChainLength: _previousChainLength,
    );

    // Create AAD from message number
    final aad = Uint8List(4);
    final view = ByteData.view(aad.buffer);
    view.setUint32(0, _sendingMessageNumber);

    // Encrypt message
    final result = await AesGcm256.encrypt(messageKey, plaintext, additionalData: aad);

    // Combine nonce and ciphertext
    final ciphertext = Uint8List.fromList([
      ...result['nonce']!,
      ...result['ciphertext']!,
    ]);

    _sendingMessageNumber++;

    return (header: header, ciphertext: ciphertext);
  }

  /// Decrypt a message
  Future<Uint8List> decrypt(
    MessageHeader header,
    Uint8List ciphertext,
  ) async {
    if (!_initialized) {
      throw StateError('Ratchet not initialized');
    }

    if (ciphertext.length < 12) {
      throw ArgumentError('Ciphertext too short');
    }

    // Extract nonce and actual ciphertext
    final nonce = ciphertext.sublist(0, 12);
    final actualCiphertext = ciphertext.sublist(12);

    // Check for skipped message key
    final skippedKeyId = _makeSkippedKeyId(header.publicKey, header.messageNumber);
    if (_skippedMessageKeys.containsKey(skippedKeyId)) {
      final messageKey = _skippedMessageKeys.remove(skippedKeyId)!;
      
      final aad = Uint8List(4);
      final view = ByteData.view(aad.buffer);
      view.setUint32(0, header.messageNumber);

      return await AesGcm256.decrypt(messageKey, actualCiphertext, nonce, additionalData: aad);
    }

    // Check if we need to perform a DH ratchet step
    if (_dhReceivingKey == null || !_bytesEqual(header.publicKey, _dhReceivingKey!)) {
      // Skip messages in the current receiving chain
      await _skipMessages(_dhReceivingKey, _receivingMessageNumber, header.previousChainLength);

      // Perform DH ratchet
      await _dhRatchet(header.publicKey);
    }

    // Skip any messages before the current one
    await _skipMessages(header.publicKey, _receivingMessageNumber, header.messageNumber);

    // Derive message key
    final derived = await HkdfSha256.deriveChainKey(_receivingChainKey!);
    _receivingChainKey = derived.chainKey;
    final messageKey = derived.messageKey;
    _receivingMessageNumber++;

    // Create AAD from message number
    final aad = Uint8List(4);
    final view = ByteData.view(aad.buffer);
    view.setUint32(0, header.messageNumber);

    return await AesGcm256.decrypt(messageKey, actualCiphertext, nonce, additionalData: aad);
  }

  Future<void> _dhRatchet(Uint8List peerPublicKey) async {
    _previousChainLength = _sendingMessageNumber;
    _sendingMessageNumber = 0;
    _receivingMessageNumber = 0;
    _dhReceivingKey = peerPublicKey;

    // Compute DH output with peer's new public key
    final dhOutput = await _dhSendingKey!.computeSharedSecret(_dhReceivingKey!);

    // Derive new root key and receiving chain key
    var derived = await HkdfSha256.deriveRootKey(_rootKey!, dhOutput);
    _rootKey = derived.rootKey;
    _receivingChainKey = derived.chainKey;

    // Generate new DH key pair
    _dhSendingKey = await X25519KeyPair.generate();

    // Compute DH output with our new key pair
    final dhOutput2 = await _dhSendingKey!.computeSharedSecret(_dhReceivingKey!);

    // Derive new root key and sending chain key
    derived = await HkdfSha256.deriveRootKey(_rootKey!, dhOutput2);
    _rootKey = derived.rootKey;
    _sendingChainKey = derived.chainKey;
  }

  Future<void> _skipMessages(
    Uint8List? publicKey,
    int start,
    int until,
  ) async {
    if (publicKey == null || until <= start) return;
    if (until - start > 1000) {
      throw StateError('Too many skipped messages');
    }
    if (_receivingChainKey == null) return;

    for (var i = start; i < until; i++) {
      final derived = await HkdfSha256.deriveChainKey(_receivingChainKey!);
      _receivingChainKey = derived.chainKey;
      
      final keyId = _makeSkippedKeyId(publicKey, i);
      _skippedMessageKeys[keyId] = derived.messageKey;
    }
    _receivingMessageNumber = until;
  }

  String _makeSkippedKeyId(Uint8List publicKey, int messageNumber) {
    final keyPrefix = publicKey.sublist(0, 8);
    return '${keyPrefix.join(',')}_$messageNumber';
  }

  bool _bytesEqual(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Get current sending public key
  Future<Uint8List?> getPublicKey() async {
    return _dhSendingKey?.getPublicKeyBytes();
  }

  /// Export state for storage
  Future<Map<String, dynamic>> export() async {
    return {
      'dh_sending_private': await _dhSendingKey?.getPrivateKeyBytes(),
      'dh_sending_public': await _dhSendingKey?.getPublicKeyBytes(),
      'dh_receiving': _dhReceivingKey,
      'root_key': _rootKey,
      'sending_chain_key': _sendingChainKey,
      'receiving_chain_key': _receivingChainKey,
      'sending_message_number': _sendingMessageNumber,
      'receiving_message_number': _receivingMessageNumber,
      'previous_chain_length': _previousChainLength,
      'skipped_keys': _skippedMessageKeys.map(
        (k, v) => MapEntry(k, List<int>.from(v)),
      ),
    };
  }

  /// Import state from storage
  Future<void> import(Map<String, dynamic> state) async {
    if (state['dh_sending_private'] != null) {
      _dhSendingKey = await X25519KeyPair.fromPrivateKey(
        Uint8List.fromList(List<int>.from(state['dh_sending_private'])),
      );
    }
    
    if (state['dh_receiving'] != null) {
      _dhReceivingKey = Uint8List.fromList(List<int>.from(state['dh_receiving']));
    }
    
    if (state['root_key'] != null) {
      _rootKey = Uint8List.fromList(List<int>.from(state['root_key']));
    }
    
    if (state['sending_chain_key'] != null) {
      _sendingChainKey = Uint8List.fromList(List<int>.from(state['sending_chain_key']));
    }
    
    if (state['receiving_chain_key'] != null) {
      _receivingChainKey = Uint8List.fromList(List<int>.from(state['receiving_chain_key']));
    }
    
    _sendingMessageNumber = state['sending_message_number'] as int? ?? 0;
    _receivingMessageNumber = state['receiving_message_number'] as int? ?? 0;
    _previousChainLength = state['previous_chain_length'] as int? ?? 0;
    
    final skipped = state['skipped_keys'] as Map<String, dynamic>?;
    if (skipped != null) {
      _skippedMessageKeys.clear();
      skipped.forEach((key, value) {
        _skippedMessageKeys[key] = Uint8List.fromList(List<int>.from(value));
      });
    }
    
    _initialized = true;
  }
}
