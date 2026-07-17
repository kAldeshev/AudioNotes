import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/repositories/user_repository.dart';

class UserRepositoryImpl implements UserRepository {
  final SharedPreferences _prefs;

  const UserRepositoryImpl(this._prefs);

  @override
  Future<AppUser?> getCurrentUser() async {
    final json = _prefs.getString(AppConstants.storedUserKey);
    if (json == null) return null;
    try {
      return AppUser.fromJson(json);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveUser(AppUser user) async {
    await _prefs.setString(AppConstants.storedUserKey, user.toJson());
  }

  @override
  Future<void> clearUser() async {
    await _prefs.remove(AppConstants.storedUserKey);
  }
}
