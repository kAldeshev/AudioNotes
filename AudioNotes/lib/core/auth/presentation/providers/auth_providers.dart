import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../../features/tasks/presentation/providers/providers.dart';
import '../../../cloud/data/repositories/cloud_repository_stub.dart';
import '../../../cloud/domain/repositories/cloud_repository.dart';
import '../../data/repositories/authentication_repository_impl.dart';
import '../../data/repositories/user_repository_impl.dart';
import '../../data/services/google_auth_service.dart';
import '../../domain/repositories/authentication_repository.dart';
import '../../domain/repositories/user_repository.dart';
import '../../domain/services/authentication_service.dart';
import '../notifiers/auth_notifier.dart';
import '../notifiers/language_notifier.dart';
import '../notifiers/theme_mode_notifier.dart';
import '../state/auth_state.dart';

// ── Secure storage ────────────────────────────────────────────────────────────

final secureStorageProvider = Provider<FlutterSecureStorage>(
  (_) => const FlutterSecureStorage(),
);

// ── Auth data layer ───────────────────────────────────────────────────────────

final authServiceProvider = Provider<AuthenticationService>((ref) {
  return GoogleAuthService(ref.watch(secureStorageProvider));
});

final userRepositoryProvider = Provider<UserRepository>((ref) {
  return UserRepositoryImpl(ref.watch(sharedPreferencesProvider));
});

final authRepositoryProvider = Provider<AuthenticationRepository>((ref) {
  return AuthenticationRepositoryImpl(
    ref.watch(authServiceProvider),
    ref.watch(userRepositoryProvider),
  );
});

// ── Cloud (stub) ──────────────────────────────────────────────────────────────

final cloudRepositoryProvider = Provider<CloudRepository>(
  (_) => const CloudRepositoryStub(),
);

// ── Auth presentation ─────────────────────────────────────────────────────────

final authStateProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(
    ref.watch(authRepositoryProvider),
    ref.watch(sharedPreferencesProvider),
  );
});

// ── Theme ─────────────────────────────────────────────────────────────────────

final themeModeProvider =
    StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  return ThemeModeNotifier(ref.watch(sharedPreferencesProvider));
});

// ── Language ──────────────────────────────────────────────────────────────────

final languageProvider =
    StateNotifierProvider<LanguageNotifier, AppLanguage>((ref) {
  return LanguageNotifier(ref.watch(sharedPreferencesProvider));
});

// ── App info ──────────────────────────────────────────────────────────────────

final packageInfoProvider = FutureProvider<PackageInfo>(
  (_) => PackageInfo.fromPlatform(),
);
