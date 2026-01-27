import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:securecall_flutter/core/utils/logger.dart';

enum SignalingMessageType {
  auth,
  authResult,
  online,
  offline,
  offer,
  answer,
  candidate,
  callRequest,
  callAccept,
  callReject,
  callEnd,
  preKeyBundle,
  keyExchange,
  chatMessage,
  delivered,
  read,
  typing,
  /// Backend may send when another user adds you as contact. Client refreshes contacts.
  contactAdded,
  /// Backend sends full contact model when a contact is added. Client updates contact list without API call.
  contactUpdated,
  /// Backend may send when a new conversation exists (e.g. someone messaged you). Client refreshes chat list.
  conversationCreated,
  /// Backend sends full conversation model when a new message arrives. Client updates chat list without API call.
  conversationUpdated,
  error,
}

class SignalingMessage {
  final SignalingMessageType type;
  final String? from;
  final String? to;
  final dynamic payload;
  final int timestamp;

  SignalingMessage({
    required this.type,
    this.from,
    this.to,
    this.payload,
    required this.timestamp,
  });

  factory SignalingMessage.fromJson(Map<String, dynamic> json) {
    return SignalingMessage(
      type: _parseType(json['type'] as String),
      from: json['from'] as String?,
      to: json['to'] as String?,
      payload: json['payload'],
      timestamp: json['timestamp'] as int,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'type': _typeToString(type),
      if (from != null) 'from': from,
      if (to != null) 'to': to,
      if (payload != null) 'payload': payload,
      'timestamp': timestamp,
    };
  }

  static SignalingMessageType _parseType(String type) {
    switch (type) {
      case 'auth': return SignalingMessageType.auth;
      case 'auth_result': return SignalingMessageType.authResult;
      case 'online': return SignalingMessageType.online;
      case 'offline': return SignalingMessageType.offline;
      case 'offer': return SignalingMessageType.offer;
      case 'answer': return SignalingMessageType.answer;
      case 'candidate': return SignalingMessageType.candidate;
      case 'call_request': return SignalingMessageType.callRequest;
      case 'call_accept': return SignalingMessageType.callAccept;
      case 'call_reject': return SignalingMessageType.callReject;
      case 'call_end': return SignalingMessageType.callEnd;
      case 'prekey_bundle': return SignalingMessageType.preKeyBundle;
      case 'key_exchange': return SignalingMessageType.keyExchange;
      case 'chat_message': return SignalingMessageType.chatMessage;
      case 'delivered': return SignalingMessageType.delivered;
      case 'read': return SignalingMessageType.read;
      case 'typing': return SignalingMessageType.typing;
      case 'contact_added': return SignalingMessageType.contactAdded;
      case 'contact_updated': return SignalingMessageType.contactUpdated;
      case 'conversation_created': return SignalingMessageType.conversationCreated;
      case 'conversation_updated': return SignalingMessageType.conversationUpdated;
      case 'error': return SignalingMessageType.error;
      default: return SignalingMessageType.error;
    }
  }

  static String _typeToString(SignalingMessageType type) {
    switch (type) {
      case SignalingMessageType.auth: return 'auth';
      case SignalingMessageType.authResult: return 'auth_result';
      case SignalingMessageType.online: return 'online';
      case SignalingMessageType.offline: return 'offline';
      case SignalingMessageType.offer: return 'offer';
      case SignalingMessageType.answer: return 'answer';
      case SignalingMessageType.candidate: return 'candidate';
      case SignalingMessageType.callRequest: return 'call_request';
      case SignalingMessageType.callAccept: return 'call_accept';
      case SignalingMessageType.callReject: return 'call_reject';
      case SignalingMessageType.callEnd: return 'call_end';
      case SignalingMessageType.preKeyBundle: return 'prekey_bundle';
      case SignalingMessageType.keyExchange: return 'key_exchange';
      case SignalingMessageType.chatMessage: return 'chat_message';
      case SignalingMessageType.delivered: return 'delivered';
      case SignalingMessageType.read: return 'read';
      case SignalingMessageType.typing: return 'typing';
      case SignalingMessageType.contactAdded: return 'contact_added';
      case SignalingMessageType.contactUpdated: return 'contact_updated';
      case SignalingMessageType.conversationCreated: return 'conversation_created';
      case SignalingMessageType.conversationUpdated: return 'conversation_updated';
      case SignalingMessageType.error: return 'error';
    }
  }
}

class SignalingClient {
  final String serverUrl;
  WebSocketChannel? _channel;
  final _messageController = StreamController<SignalingMessage>.broadcast();
  final _connectionController = StreamController<bool>.broadcast();
  bool _isConnected = false;
  Timer? _reconnectTimer;
  String? _token;

  SignalingClient({required this.serverUrl});

  Stream<SignalingMessage> get messages => _messageController.stream;
  Stream<bool> get connectionState => _connectionController.stream;
  bool get isConnected => _isConnected;

  Future<void> connect(String token) async {
    _token = token;
    await _connect();
  }

  Future<void> _connect() async {
    if (_token == null) return;

    try {
      final uri = Uri.parse('$serverUrl?token=$_token');
      _channel = WebSocketChannel.connect(uri);
      
      _channel!.stream.listen(
        _onMessage,
        onError: _onError,
        onDone: _onDone,
      );

      _isConnected = true;
      _connectionController.add(true);
    } catch (e) {
      _isConnected = false;
      _connectionController.add(false);
      _scheduleReconnect();
    }
  }

  void _onMessage(dynamic data) {
    try {
      final dataString = data as String;
      
      // Server may send multiple JSON objects separated by newlines in one frame
      // Split by newline and parse each JSON object separately
      final lines = dataString.split('\n');
      
      // If only one line (or no newlines), try parsing as single JSON first
      if (lines.length == 1) {
        try {
          final json = jsonDecode(dataString.trim()) as Map<String, dynamic>;
          final message = SignalingMessage.fromJson(json);
          _messageController.add(message);
          return;
        } catch (e) {
          AppLogger.error('Failed to parse signaling message as single JSON', e);
          return;
        }
      }
      
      // Multiple lines - parse each line separately
      for (final line in lines) {
        final trimmedLine = line.trim();
        if (trimmedLine.isEmpty) continue;
        
        try {
          final json = jsonDecode(trimmedLine) as Map<String, dynamic>;
          final message = SignalingMessage.fromJson(json);
          _messageController.add(message);
        } catch (e) {
          AppLogger.warning('Failed to parse signaling message line: $trimmedLine $e',);
        }
      }
    } catch (e) {
      AppLogger.error('Failed to parse signaling message', e);
    }
  }

  void _onError(dynamic error) {
    AppLogger.error('WebSocket error', error);
    _isConnected = false;
    _connectionController.add(false);
    _scheduleReconnect();
  }

  void _onDone() {
    _isConnected = false;
    _connectionController.add(false);
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 5), _connect);
  }

  void send(SignalingMessage message) {
    if (_channel != null && _isConnected) {
      _channel!.sink.add(jsonEncode(message.toJson()));
    }
  }

  void sendOffer(String to, String sdp) {
    send(SignalingMessage(
      type: SignalingMessageType.offer,
      to: to,
      payload: {'sdp': sdp, 'type': 'offer'},
      timestamp: DateTime.now().millisecondsSinceEpoch ~/ 1000,
    ));
  }

  void sendAnswer(String to, String sdp) {
    send(SignalingMessage(
      type: SignalingMessageType.answer,
      to: to,
      payload: {'sdp': sdp, 'type': 'answer'},
      timestamp: DateTime.now().millisecondsSinceEpoch ~/ 1000,
    ));
  }

  void sendIceCandidate(String to, Map<String, dynamic> candidate) {
    send(SignalingMessage(
      type: SignalingMessageType.candidate,
      to: to,
      payload: candidate,
      timestamp: DateTime.now().millisecondsSinceEpoch ~/ 1000,
    ));
  }

  void sendCallRequest(String to, String callType) {
    send(SignalingMessage(
      type: SignalingMessageType.callRequest,
      to: to,
      payload: {'call_type': callType},
      timestamp: DateTime.now().millisecondsSinceEpoch ~/ 1000,
    ));
  }

  void sendCallAccept(String to) {
    send(SignalingMessage(
      type: SignalingMessageType.callAccept,
      to: to,
      timestamp: DateTime.now().millisecondsSinceEpoch ~/ 1000,
    ));
  }

  void sendCallReject(String to) {
    send(SignalingMessage(
      type: SignalingMessageType.callReject,
      to: to,
      timestamp: DateTime.now().millisecondsSinceEpoch ~/ 1000,
    ));
  }

  void sendCallEnd(String to) {
    send(SignalingMessage(
      type: SignalingMessageType.callEnd,
      to: to,
      timestamp: DateTime.now().millisecondsSinceEpoch ~/ 1000,
    ));
  }

  void sendChatMessage(String to, String content, {Map<String, dynamic>? additionalPayload}) {
    send(SignalingMessage(
      type: SignalingMessageType.chatMessage,
      to: to,
      payload: {
        'content': content,
        ...?additionalPayload,
      },
      timestamp: DateTime.now().millisecondsSinceEpoch ~/ 1000,
    ));
  }

  void disconnect() {
    _reconnectTimer?.cancel();
    _channel?.sink.close();
    _channel = null;
    _isConnected = false;
    _connectionController.add(false);
  }

  void dispose() {
    disconnect();
    _messageController.close();
    _connectionController.close();
  }
}
