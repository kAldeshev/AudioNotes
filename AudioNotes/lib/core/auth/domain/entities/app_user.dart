import 'dart:convert';

import 'package:equatable/equatable.dart';

class AppUser extends Equatable {
  const AppUser({
    required this.id,
    required this.displayName,
    required this.email,
    this.photoUrl,
    required this.provider,
    required this.createdAt,
    this.firebaseUid,
  });

  final String id;
  final String displayName;
  final String email;
  final String? photoUrl;
  final String provider;
  final DateTime createdAt;

  /// Firebase Auth UID — set after first Firebase sign-in.
  /// Null in offline mode or before Firebase is configured.
  final String? firebaseUid;

  static const _keep = Object();

  AppUser copyWith({
    String? id,
    String? displayName,
    String? email,
    Object? photoUrl = _keep,
    String? provider,
    DateTime? createdAt,
    Object? firebaseUid = _keep,
  }) =>
      AppUser(
        id: id ?? this.id,
        displayName: displayName ?? this.displayName,
        email: email ?? this.email,
        photoUrl: photoUrl == _keep ? this.photoUrl : photoUrl as String?,
        provider: provider ?? this.provider,
        createdAt: createdAt ?? this.createdAt,
        firebaseUid:
            firebaseUid == _keep ? this.firebaseUid : firebaseUid as String?,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'displayName': displayName,
        'email': email,
        'photoUrl': photoUrl,
        'provider': provider,
        'createdAt': createdAt.millisecondsSinceEpoch,
        'firebase_uid': firebaseUid,
      };

  factory AppUser.fromMap(Map<String, dynamic> map) => AppUser(
        id: map['id'] as String,
        displayName: map['displayName'] as String,
        email: map['email'] as String,
        photoUrl: map['photoUrl'] as String?,
        provider: map['provider'] as String,
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] as int),
        firebaseUid: map['firebase_uid'] as String?,
      );

  String toJson() => jsonEncode(toMap());

  factory AppUser.fromJson(String source) =>
      AppUser.fromMap(jsonDecode(source) as Map<String, dynamic>);

  @override
  List<Object?> get props =>
      [id, displayName, email, photoUrl, provider, createdAt, firebaseUid];
}
