import 'package:equatable/equatable.dart';

import '../../../../features/shared_projects/domain/entities/project_member.dart';

class Project extends Equatable {
  const Project({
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

  // Sharing fields — null/false/[] for local-only projects
  final String? ownerId;
  final String? ownerEmail;
  final String? ownerDisplayName;
  final bool isShared;
  final List<ProjectMember> members;
  final DateTime? lastModified;

  static const _keep = Object();

  Project copyWith({
    String? id,
    String? name,
    DateTime? createdAt,
    int? color,
    Object? ownerId = _keep,
    Object? ownerEmail = _keep,
    Object? ownerDisplayName = _keep,
    bool? isShared,
    List<ProjectMember>? members,
    Object? lastModified = _keep,
  }) =>
      Project(
        id: id ?? this.id,
        name: name ?? this.name,
        createdAt: createdAt ?? this.createdAt,
        color: color ?? this.color,
        ownerId: ownerId == _keep ? this.ownerId : ownerId as String?,
        ownerEmail:
            ownerEmail == _keep ? this.ownerEmail : ownerEmail as String?,
        ownerDisplayName: ownerDisplayName == _keep
            ? this.ownerDisplayName
            : ownerDisplayName as String?,
        isShared: isShared ?? this.isShared,
        members: members ?? this.members,
        lastModified: lastModified == _keep
            ? this.lastModified
            : lastModified as DateTime?,
      );

  @override
  List<Object?> get props => [
        id,
        name,
        createdAt,
        color,
        ownerId,
        ownerEmail,
        ownerDisplayName,
        isShared,
        members,
        lastModified,
      ];
}
