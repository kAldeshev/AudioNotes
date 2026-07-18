import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/firestore_shared_project_datasource.dart';
import '../../data/repositories/shared_project_repository_impl.dart';
import '../../domain/repositories/shared_project_repository.dart';

final firestoreSharedProjectDatasourceProvider =
    Provider<FirestoreSharedProjectDatasource>((ref) {
  return FirestoreSharedProjectDatasource(FirebaseFirestore.instance);
});

final sharedProjectRepositoryProvider = Provider<SharedProjectRepository>(
  (ref) => SharedProjectRepositoryImpl(
    ref.watch(firestoreSharedProjectDatasourceProvider),
  ),
);
