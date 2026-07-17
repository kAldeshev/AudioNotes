import '../entities/app_user.dart';

abstract class UserRepository {
  Future<AppUser?> getCurrentUser();
  Future<void> saveUser(AppUser user);
  Future<void> clearUser();
}
