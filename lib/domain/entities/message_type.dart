enum MessageType {
  text,
  voice,
}

extension MessageTypeX on MessageType {
  String get value {
    switch (this) {
      case MessageType.text:
        return 'text';
      case MessageType.voice:
        return 'voice';
    }
  }

  static MessageType fromString(String? v) {
    switch (v?.toLowerCase()) {
      case 'voice':
        return MessageType.voice;
      default:
        return MessageType.text;
    }
  }
}
