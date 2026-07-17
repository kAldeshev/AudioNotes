import 'package:equatable/equatable.dart';

import '../../domain/entities/app_user.dart';
import '../../domain/entities/auth_status.dart';

class AuthState extends Equatable {
  final AuthStatus status;
  final AppUser? user;
  final bool isLoading;
  final String? errorMessage;
  final bool hasCompletedOnboarding;

  const AuthState({
    this.status = AuthStatus.initial,
    this.user,
    this.isLoading = false,
    this.errorMessage,
    this.hasCompletedOnboarding = false,
  });

  static const Object _keep = Object();

  AuthState copyWith({
    AuthStatus? status,
    Object? user = _keep,
    bool? isLoading,
    Object? errorMessage = _keep,
    bool? hasCompletedOnboarding,
  }) =>
      AuthState(
        status: status ?? this.status,
        user: identical(user, _keep) ? this.user : user as AppUser?,
        isLoading: isLoading ?? this.isLoading,
        errorMessage: identical(errorMessage, _keep)
            ? this.errorMessage
            : errorMessage as String?,
        hasCompletedOnboarding:
            hasCompletedOnboarding ?? this.hasCompletedOnboarding,
      );

  bool get isAuthenticated => status == AuthStatus.authenticated;
  bool get isOffline => status == AuthStatus.offline;
  bool get isSignedIn => status == AuthStatus.authenticated;

  @override
  List<Object?> get props => [
        status,
        user,
        isLoading,
        errorMessage,
        hasCompletedOnboarding,
      ];
}
