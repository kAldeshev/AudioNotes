import 'package:equatable/equatable.dart';

class ProjectMember extends Equatable {
  const ProjectMember({
    required this.userId,
    required this.email,
    required this.displayName,
    required this.joinedAt,
  });

  final String userId;
  final String email;
  final String displayName;
  final DateTime joinedAt;

  Map<String, dynamic> toMap() => {
        'userId': userId,
        'email': email,
        'displayName': displayName,
        'joinedAt': joinedAt.millisecondsSinceEpoch,
      };

  factory ProjectMember.fromMap(Map<String, dynamic> map) => ProjectMember(
        userId: map['userId'] as String,
        email: map['email'] as String,
        displayName: map['displayName'] as String,
        joinedAt: DateTime.fromMillisecondsSinceEpoch(map['joinedAt'] as int),
      );

  @override
  List<Object?> get props => [userId, email, displayName, joinedAt];
}
