import '../../domain/entities/project.dart';

class ProjectModel {
  static const String tableName = 'projects';

  static const String createTableSQL = '''
    CREATE TABLE $tableName (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      created_at INTEGER NOT NULL,
      color INTEGER NOT NULL DEFAULT 0
    )
  ''';

  final String id;
  final String name;
  final DateTime createdAt;
  final int color;

  const ProjectModel({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.color,
  });

  factory ProjectModel.fromMap(Map<String, dynamic> map) => ProjectModel(
        id: map['id'] as String,
        name: map['name'] as String,
        createdAt:
            DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
        color: map['color'] as int? ?? 0,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'created_at': createdAt.millisecondsSinceEpoch,
        'color': color,
      };

  factory ProjectModel.fromEntity(Project project) => ProjectModel(
        id: project.id,
        name: project.name,
        createdAt: project.createdAt,
        color: project.color,
      );

  Project toEntity() => Project(
        id: id,
        name: name,
        createdAt: createdAt,
        color: color,
      );
}
