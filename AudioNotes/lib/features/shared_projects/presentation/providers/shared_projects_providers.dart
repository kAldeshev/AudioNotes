import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/presentation/providers/auth_providers.dart';
import '../../../../core/auth/presentation/state/auth_state.dart';
import '../../../tasks/presentation/providers/providers.dart';
import '../notifiers/shared_projects_notifier.dart';
import '../state/shared_projects_state.dart';
import 'shared_repo_provider.dart';

export 'shared_repo_provider.dart' show sharedProjectRepositoryProvider;

final sharedProjectsProvider =
    StateNotifierProvider<SharedProjectsNotifier, SharedProjectsState>((ref) {
  final notifier = SharedProjectsNotifier(
    repo: ref.watch(sharedProjectRepositoryProvider),
    localDatasource: ref.watch(taskLocalDatasourceProvider),
    projectRepo: ref.watch(projectRepositoryProvider),
    ref: ref,
  );

  // Auto-init / reset when authentication changes.
  ref.listen<AuthState>(
    authStateProvider,
    (prev, next) {
      final uid = next.user?.firebaseUid;
      if (uid != null && prev?.user?.firebaseUid != uid) {
        notifier.init(next.user!, uid);
        // Propagate UID to TasksNotifier for Firestore write-sync.
        ref.read(currentFirebaseUidProvider.notifier).state = uid;
      } else if (next.user == null && prev?.user != null) {
        notifier.reset();
        ref.read(currentFirebaseUidProvider.notifier).state = null;
      }
    },
    fireImmediately: true,
  );

  return notifier;
});
