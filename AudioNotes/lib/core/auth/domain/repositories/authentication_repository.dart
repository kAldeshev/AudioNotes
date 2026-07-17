import '../entities/app_user.dart';

abstract class AuthenticationRepository {
  Future<AppUser> signInWithGoogle();
  Future<AppUser?> signInSilently();
  Future<void> signOut();
  Future<AppUser?> getCachedUser();
}
