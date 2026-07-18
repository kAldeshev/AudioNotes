import 'package:equatable/equatable.dart';

import '../../domain/entities/project_invitation.dart';

class SharedProjectsState extends Equatable {
  const SharedProjectsState({
    this.pendingInvitations = const [],
    this.isLoading = false,
    this.errorMessage,
    this.successMessage,
  });

  final List<ProjectInvitation> pendingInvitations;
  final bool isLoading;
  final String? errorMessage;
  final String? successMessage;

  static const _keep = Object();

  SharedProjectsState copyWith({
    List<ProjectInvitation>? pendingInvitations,
    bool? isLoading,
    Object? errorMessage = _keep,
    Object? successMessage = _keep,
  }) =>
      SharedProjectsState(
        pendingInvitations: pendingInvitations ?? this.pendingInvitations,
        isLoading: isLoading ?? this.isLoading,
        errorMessage:
            errorMessage == _keep ? this.errorMessage : errorMessage as String?,
        successMessage: successMessage == _keep
            ? this.successMessage
            : successMessage as String?,
      );

  @override
  List<Object?> get props =>
      [pendingInvitations, isLoading, errorMessage, successMessage];
}
