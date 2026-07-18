import 'package:equatable/equatable.dart';

enum InvitationStatus { pending, accepted, declined }

class ProjectInvitation extends Equatable {
  const ProjectInvitation({
    required this.id,
    required this.projectId,
    required this.projectName,
    required this.projectColor,
    required this.ownerId,
    required this.ownerEmail,
    required this.ownerDisplayName,
    required this.inviteeEmail,
    required this.status,
    required this.createdAt,
    required this.expiresAt,
  });

  final String id;
  final String projectId;
  final String projectName;
  final int projectColor;
  final String ownerId;
  final String ownerEmail;
  final String ownerDisplayName;
  final String inviteeEmail;
  final InvitationStatus status;
  final DateTime createdAt;
  final DateTime expiresAt;

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  Map<String, dynamic> toFirestore() => {
        'projectId': projectId,
        'projectName': projectName,
        'projectColor': projectColor,
        'ownerId': ownerId,
        'ownerEmail': ownerEmail,
        'ownerDisplayName': ownerDisplayName,
        'inviteeEmail': inviteeEmail,
        'status': status.name,
        'createdAt': createdAt.millisecondsSinceEpoch,
        'expiresAt': expiresAt.millisecondsSinceEpoch,
      };

  factory ProjectInvitation.fromFirestore(
          String id, Map<String, dynamic> data) =>
      ProjectInvitation(
        id: id,
        projectId: data['projectId'] as String,
        projectName: data['projectName'] as String,
        projectColor: (data['projectColor'] as num?)?.toInt() ?? 0,
        ownerId: data['ownerId'] as String,
        ownerEmail: data['ownerEmail'] as String,
        ownerDisplayName: data['ownerDisplayName'] as String,
        inviteeEmail: data['inviteeEmail'] as String,
        status: InvitationStatus.values.firstWhere(
          (s) => s.name == data['status'],
          orElse: () => InvitationStatus.pending,
        ),
        createdAt:
            DateTime.fromMillisecondsSinceEpoch(data['createdAt'] as int),
        expiresAt:
            DateTime.fromMillisecondsSinceEpoch(data['expiresAt'] as int),
      );

  @override
  List<Object?> get props => [
        id,
        projectId,
        projectName,
        projectColor,
        ownerId,
        ownerEmail,
        ownerDisplayName,
        inviteeEmail,
        status,
        createdAt,
        expiresAt,
      ];
}
