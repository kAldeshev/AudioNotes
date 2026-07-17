import '../../domain/entities/app_user.dart';
import '../../domain/repositories/authentication_repository.dart';
import '../../domain/repositories/user_repository.dart';
import '../../domain/services/authentication_service.dart';

class AuthenticationRepositoryImpl implements AuthenticationRepository {
  final AuthenticationService _authService;
  final UserRepository _userRepository;

  const AuthenticationRepositoryImpl(this._authService, this._userRepository);

  @override
  Future<AppUser> signInWithGoogle() async {
    final user = await _authService.signInWithGoogle();
    await _userRepository.saveUser(user);
    return user;
  }

  @override
  Future<AppUser?> signInSilently() async {
    final user = await _authService.signInSilently();
    if (user != null) await _userRepository.saveUser(user);
    return user;
  }

  @override
  Future<void> signOut() async {
    await _authService.signOut();
    await _userRepository.clearUser();
  }

  @override
  Future<AppUser?> getCachedUser() => _userRepository.getCurrentUser();
}
