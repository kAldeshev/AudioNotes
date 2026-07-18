import 'package:equatable/equatable.dart';

enum AIRole { user, assistant }

class AIMessage extends Equatable {
  const AIMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.timestamp,
  });

  final String id;
  final AIRole role;
  final String content;
  final DateTime timestamp;

  Map<String, dynamic> toMap() => {
        'id': id,
        'role': role.name,
        'content': content,
        'timestamp': timestamp.millisecondsSinceEpoch,
      };

  factory AIMessage.fromMap(Map<String, dynamic> map) => AIMessage(
        id: map['id'] as String,
        role: AIRole.values.firstWhere((r) => r.name == map['role']),
        content: map['content'] as String,
        timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int),
      );

  @override
  List<Object?> get props => [id, role, content, timestamp];
}
