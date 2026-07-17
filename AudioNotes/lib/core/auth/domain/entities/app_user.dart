import 'dart:convert';

import 'package:equatable/equatable.dart';

class AppUser extends Equatable {
  final String id;
  final String displayName;
  final String email;
  final String? photoUrl;
  final String provider;
  final DateTime createdAt;

  const AppUser({
    required this.id,
    required this.displayName,
    required this.email,
    this.photoUrl,
    required this.provider,
    required this.createdAt,
  });

  AppUser copyWith({
    String? id,
    String? displayName,
    String? email,
    String? photoUrl,
    String? provider,
    DateTime? createdAt,
  }) =>
      AppUser(
        id: id ?? this.id,
        displayName: displayName ?? this.displayName,
        email: email ?? this.email,
        photoUrl: photoUrl ?? this.photoUrl,
        provider: provider ?? this.provider,
        createdAt: createdAt ?? this.createdAt,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'displayName': displayName,
        'email': email,
        'photoUrl': photoUrl,
        'provider': provider,
        'createdAt': createdAt.millisecondsSinceEpoch,
      };

  factory AppUser.fromMap(Map<String, dynamic> map) => AppUser(
        id: map['id'] as String,
        displayName: map['displayName'] as String,
        email: map['email'] as String,
        photoUrl: map['photoUrl'] as String?,
        provider: map['provider'] as String,
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] as int),
      );

  String toJson() => jsonEncode(toMap());

  factory AppUser.fromJson(String source) =>
      AppUser.fromMap(jsonDecode(source) as Map<String, dynamic>);

  @override
  List<Object?> get props =>
      [id, displayName, email, photoUrl, provider, createdAt];
}
