import 'dart:convert';

import '../../../../features/shared_projects/domain/entities/project_member.dart';
import '../../domain/entities/project.dart';

class ProjectModel {
  static const String tableName = 'projects';

  static const String createTableSQL = '''
    CREATE TABLE $tableName (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      created_at INTEGER NOT NULL,
      color INTEGER NOT NULL DEFAULT 0,
      owner_id TEXT,
      owner_email TEXT,
      owner_display_name TEXT,
      is_shared INTEGER NOT NULL DEFAULT 0,
      member_ids TEXT NOT NULL DEFAULT '[]',
      last_modified INTEGER
    )
  ''';

  const ProjectModel({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.color,
    this.ownerId,
    this.ownerEmail,
    this.ownerDisplayName,
    this.isShared = false,
    this.members = const [],
    this.lastModified,
  });

  final String id;
  final String name;
  final DateTime createdAt;
  final int color;
  final String? ownerId;
  final String? ownerEmail;
  final String? ownerDisplayName;
  final bool isShared;
  final List<ProjectMember> members;
  final DateTime? lastModified;

  factory ProjectModel.fromMap(Map<String, dynamic> map) {
    List<ProjectMember> members = [];
    try {
      final raw = map['member_ids'] as String? ?? '[]';
      final decoded = jsonDecode(raw) as List<dynamic>;
      members = decoded
          .cast<Map<String, dynamic>>()
          .map(ProjectMember.fromMap)
          .toList();
    } catch (_) {}

    return ProjectModel(
      id: map['id'] as String,
      name: map['name'] as String,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      color: map['color'] as int? ?? 0,
      ownerId: map['owner_id'] as String?,
      ownerEmail: map['owner_email'] as String?,
      ownerDisplayName: map['owner_display_name'] as String?,
      isShared: (map['is_shared'] as int? ?? 0) == 1,
      members: members,
      lastModified: map['last_modified'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['last_modified'] as int)
          : null,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'created_at': createdAt.millisecondsSinceEpoch,
        'color': color,
        'owner_id': ownerId,
        'owner_email': ownerEmail,
        'owner_display_name': ownerDisplayName,
        'is_shared': isShared ? 1 : 0,
        'member_ids': jsonEncode(members.map((m) => m.toMap()).toList()),
        'last_modified': lastModified?.millisecondsSinceEpoch,
      };

  factory ProjectModel.fromEntity(Project project) => ProjectModel(
        id: project.id,
        name: project.name,
        createdAt: project.createdAt,
        color: project.color,
        ownerId: project.ownerId,
        ownerEmail: project.ownerEmail,
        ownerDisplayName: project.ownerDisplayName,
        isShared: project.isShared,
        members: project.members,
        lastModified: project.lastModified,
      );

  Project toEntity() => Project(
        id: id,
        name: name,
        createdAt: createdAt,
        color: color,
        ownerId: ownerId,
        ownerEmail: ownerEmail,
        ownerDisplayName: ownerDisplayName,
        isShared: isShared,
        members: members,
        lastModified: lastModified,
      );
}
