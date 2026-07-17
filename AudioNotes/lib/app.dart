import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/auth/domain/entities/auth_status.dart';
import 'core/auth/presentation/providers/auth_providers.dart';
import 'core/auth/presentation/state/auth_state.dart';
import 'core/theme/app_theme.dart';
import 'features/tasks/presentation/screens/tasks_screen.dart';
import 'features/welcome/presentation/screens/welcome_screen.dart';

class AudioNotesApp extends ConsumerWidget {
  const AudioNotesApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: 'AudioNotes',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      home: const _AppRouter(),
    );
  }
}

class _AppRouter extends ConsumerWidget {
  const _AppRouter();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    return _homeFor(authState);
  }

  Widget _homeFor(AuthState auth) {
    if (auth.status == AuthStatus.initial) {
      return const _SplashScreen();
    }
    if (!auth.hasCompletedOnboarding) {
      return const WelcomeScreen();
    }
    return const TasksScreen();
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}
