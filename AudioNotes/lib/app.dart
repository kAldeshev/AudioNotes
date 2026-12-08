import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'core/auth/domain/entities/auth_status.dart';
import 'core/auth/presentation/providers/auth_providers.dart';
import 'core/auth/presentation/state/auth_state.dart';
import 'core/l10n/l10n.dart';
import 'core/theme/app_theme.dart';
import 'features/tasks/presentation/screens/tasks_screen.dart';
import 'features/welcome/presentation/screens/welcome_screen.dart';

class AudioNotesApp extends ConsumerWidget {
  const AudioNotesApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(languageProvider).resolve(
          WidgetsBinding.instance.platformDispatcher.locale.languageCode,
        );
    // Set before building, so every tr() below uses the new language.
    L10n.current = locale;
    Intl.defaultLocale = locale.name;

    return MaterialApp(
      // A new language rebuilds the whole app, as tr() is not a dependency.
      key: ValueKey(locale),
      title: tr('AudioNotes'),
      locale: Locale(locale.name),
      supportedLocales: const [Locale('en'), Locale('ru')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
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
