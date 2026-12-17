import 'package:flutter/foundation.dart';

enum ChatRole { system, user, ai }

@immutable
class ChatMessage {
  const ChatMessage({
    required this.role,
    required this.text,
    required this.timestamp,
  });

  final ChatRole role;
  final String text;
  final DateTime timestamp;
}
