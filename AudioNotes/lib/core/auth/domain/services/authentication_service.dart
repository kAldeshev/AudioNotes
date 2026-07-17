import '../entities/app_user.dart';

abstract class AuthenticationService {
  Future<AppUser> signInWithGoogle();
  Future<AppUser?> signInSilently();
  Future<void> signOut();
}
