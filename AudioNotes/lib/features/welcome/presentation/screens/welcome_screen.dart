import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/presentation/providers/auth_providers.dart';
import '../../../../core/auth/presentation/state/auth_state.dart';
import '../../../../core/design/motion.dart';
import '../../../../core/l10n/l10n.dart';

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  @override
  void initState() {
    super.initState();
    // Listen for errors from auth state
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authState = ref.watch(authStateProvider);

    ref.listen<AuthState>(authStateProvider, (_, next) {
      if (next.errorMessage != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.errorMessage!),
            action: SnackBarAction(
              label: 'OK',
              onPressed: () =>
                  ref.read(authStateProvider.notifier).clearError(),
            ),
          ),
        );
      }
    });

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(flex: 2),
              _buildHero(theme),
              const Spacer(flex: 3),
              _buildActions(authState, theme),
              const SizedBox(height: 48),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHero(ThemeData theme) {
    return Column(
      children: [
        Icon(
          Icons.mic_rounded,
          size: 80,
          color: theme.colorScheme.primary,
        ).animate().fadeIn(duration: 400.ms).scaleXY(
              begin: 0.9,
              end: 1,
              duration: 420.ms,
              curve: AppMotion.curve,
            ),
        const SizedBox(height: 32),
        Text(
          tr('Voice ToDo'),
          style: TextStyle(
            fontSize: 36,
            letterSpacing: -0.7,
            height: 1.1,
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.onSurface,
          ),
          textAlign: TextAlign.center,
        ).animate().fadeIn(duration: 400.ms, delay: 150.ms).slideY(
              begin: 0.2,
              end: 0,
              duration: 400.ms,
              delay: 150.ms,
              curve: Curves.easeOut,
            ),
        const SizedBox(height: 12),
        Text(
          tr('Organise your life with AI.'),
          style: TextStyle(
            fontSize: 16,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
            fontWeight: FontWeight.w400,
          ),
          textAlign: TextAlign.center,
        ).animate().fadeIn(duration: 400.ms, delay: 300.ms),
      ],
    );
  }

  Widget _buildActions(AuthState authState, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: authState.isLoading
              ? null
              : () => ref.read(authStateProvider.notifier).signInWithGoogle(),
          icon: authState.isLoading
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: theme.colorScheme.onPrimary,
                  ),
                )
              : const Icon(Icons.login_rounded, size: 20),
          label: Text(
            authState.isLoading
                ? tr('Signing in…')
                : tr('Continue with Google'),
          ),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
        ).animate().fadeIn(duration: 400.ms, delay: 450.ms).slideY(
              begin: 0.15,
              end: 0,
              duration: 400.ms,
              delay: 450.ms,
              curve: Curves.easeOut,
            ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: authState.isLoading
              ? null
              : () => ref.read(authStateProvider.notifier).continueOffline(),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          child: Text(
            tr('Continue Offline'),
            style: TextStyle(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ).animate().fadeIn(duration: 400.ms, delay: 550.ms),
      ],
    );
  }
}
