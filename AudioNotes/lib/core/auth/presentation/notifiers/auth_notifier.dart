import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/l10n/l10n.dart';
import '../../domain/entities/auth_exceptions.dart';
import '../../domain/entities/auth_status.dart';
import '../../domain/repositories/authentication_repository.dart';
import '../state/auth_state.dart';

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthenticationRepository _repository;
  final SharedPreferences _prefs;

  AuthNotifier(this._repository, this._prefs)
      : super(AuthState(
          hasCompletedOnboarding:
              _prefs.getBool(AppConstants.onboardingCompletedKey) ?? false,
        )) {
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      final isOfflineMode =
          _prefs.getBool(AppConstants.offlineModeKey) ?? false;

      if (isOfflineMode) {
        final cachedUser = await _repository.getCachedUser();
        state = state.copyWith(
          status: AuthStatus.offline,
          user: cachedUser,
        );
        return;
      }

      // Attempt silent sign-in to restore previous session
      // Without a limit a stuck Play Services call leaves the splash forever.
      final user = await _repository
          .signInSilently()
          .timeout(const Duration(seconds: 10), onTimeout: () => null);
      if (user != null) {
        state = state.copyWith(
          status: AuthStatus.authenticated,
          user: user,
        );
      } else {
        // Check if there's a cached user (signed in before but token expired)
        final cached = await _repository.getCachedUser();
        state = state.copyWith(
          status: AuthStatus.unauthenticated,
          user: cached,
        );
      }
    } catch (_) {
      state = state.copyWith(status: AuthStatus.unauthenticated);
    }
  }

  /// Restores the session if startup sign-in failed, e.g. without a network.
  Future<void> retrySilentSignIn() async {
    if (state.status != AuthStatus.unauthenticated ||
        state.user == null ||
        state.isLoading) {
      return;
    }
    final user = await _repository
        .signInSilently()
        .timeout(const Duration(seconds: 20), onTimeout: () => null);
    if (user == null ||
        !mounted ||
        state.isLoading ||
        state.status != AuthStatus.unauthenticated) {
      return;
    }
    state = state.copyWith(status: AuthStatus.authenticated, user: user);
  }

  Future<void> signInWithGoogle() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final user = await _repository.signInWithGoogle();
      await _prefs.setBool(AppConstants.onboardingCompletedKey, true);
      await _prefs.setBool(AppConstants.offlineModeKey, false);
      state = state.copyWith(
        status: AuthStatus.authenticated,
        user: user,
        isLoading: false,
        hasCompletedOnboarding: true,
      );
    } on AuthCancelledException {
      state = state.copyWith(isLoading: false);
    } on AuthException catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.message,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: tr('Sign in failed. Please check your connection.'),
      );
    }
  }

  Future<void> continueOffline() async {
    await _prefs.setBool(AppConstants.offlineModeKey, true);
    await _prefs.setBool(AppConstants.onboardingCompletedKey, true);
    state = state.copyWith(
      status: AuthStatus.offline,
      isLoading: false,
      hasCompletedOnboarding: true,
    );
  }

  Future<void> signOut() async {
    try {
      await _repository.signOut();
    } catch (_) {}
    await _prefs.setBool(AppConstants.offlineModeKey, true);
    state = state.copyWith(
      status: AuthStatus.offline,
      user: null,
      isLoading: false,
      errorMessage: null,
    );
  }

  void clearError() {
    state = state.copyWith(errorMessage: null);
  }
}
