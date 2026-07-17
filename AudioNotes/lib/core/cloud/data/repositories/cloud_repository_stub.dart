import '../../domain/repositories/cloud_repository.dart';

class CloudRepositoryStub implements CloudRepository {
  const CloudRepositoryStub();

  @override
  Future<bool> isAvailable() async => false;
}
