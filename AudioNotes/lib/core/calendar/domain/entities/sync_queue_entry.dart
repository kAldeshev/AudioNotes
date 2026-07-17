import 'package:equatable/equatable.dart';

enum SyncOperation { create, update, delete }

class SyncQueueEntry extends Equatable {
  final String id;
  final String taskId;
  final SyncOperation operation;
  final String payload;
  final DateTime createdAt;
  final int retryCount;

  const SyncQueueEntry({
    required this.id,
    required this.taskId,
    required this.operation,
    required this.payload,
    required this.createdAt,
    this.retryCount = 0,
  });

  factory SyncQueueEntry.fromMap(Map<String, dynamic> map) => SyncQueueEntry(
        id: map['id'] as String,
        taskId: map['task_id'] as String,
        operation: _operationFrom(map['operation'] as String),
        payload: map['payload'] as String,
        createdAt:
            DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
        retryCount: map['retry_count'] as int? ?? 0,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'task_id': taskId,
        'operation': operation.name,
        'payload': payload,
        'created_at': createdAt.millisecondsSinceEpoch,
        'retry_count': retryCount,
      };

  SyncQueueEntry incrementRetry() => SyncQueueEntry(
        id: id,
        taskId: taskId,
        operation: operation,
        payload: payload,
        createdAt: createdAt,
        retryCount: retryCount + 1,
      );

  static SyncOperation _operationFrom(String name) {
    switch (name) {
      case 'create':
        return SyncOperation.create;
      case 'update':
        return SyncOperation.update;
      default:
        return SyncOperation.delete;
    }
  }

  @override
  List<Object?> get props =>
      [id, taskId, operation, payload, createdAt, retryCount];
}
