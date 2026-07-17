import 'package:equatable/equatable.dart';

class Project extends Equatable {
  final String id;
  final String name;
  final DateTime createdAt;
  final int color;

  const Project({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.color,
  });

  Project copyWith({
    String? id,
    String? name,
    DateTime? createdAt,
    int? color,
  }) =>
      Project(
        id: id ?? this.id,
        name: name ?? this.name,
        createdAt: createdAt ?? this.createdAt,
        color: color ?? this.color,
      );

  @override
  List<Object?> get props => [id, name, createdAt, color];
}
