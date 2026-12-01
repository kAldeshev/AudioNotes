import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../../core/constants/app_constants.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/entities/auth_exceptions.dart';
import '../../domain/services/authentication_service.dart';

class GoogleAuthService implements AuthenticationService {
  static const _accessTokenKey = 'google_access_token';
  static const _idTokenKey = 'google_id_token';

  final FlutterSecureStorage _secureStorage;
  final GoogleSignIn _googleSignIn;

  GoogleAuthService(this._secureStorage)
      : _googleSignIn = GoogleSignIn(
          scopes: ['email', 'profile'],
          // Use the project's Web OAuth client explicitly for Firebase token
          // exchange instead of relying on Android resource auto-discovery.
          serverClientId:
              '45235317547-p4t99uqgjel5e7i3erojreqt9fm6qaec.apps.googleusercontent.com',
        );

  @override
  Future<AppUser> signInWithGoogle() async {
    try {
      final account = await _googleSignIn.signIn();
      if (account == null) throw const AuthCancelledException();

      final auth = await account.authentication;

      try {
        if (auth.accessToken != null) {
          await _secureStorage.write(
              key: _accessTokenKey, value: auth.accessToken);
        }
        if (auth.idToken != null) {
          await _secureStorage.write(key: _idTokenKey, value: auth.idToken);
        }
      } catch (_) {}

      final firebaseUid = await _signIntoFirebase(auth);

      return AppUser(
        id: account.id,
        displayName: account.displayName ?? account.email.split('@').first,
        email: account.email,
        photoUrl: account.photoUrl,
        provider: 'google',
        createdAt: DateTime.now(),
        firebaseUid: firebaseUid,
      );
    } on AuthCancelledException {
      rethrow;
    } on PlatformException catch (e) {
      final details = e.message ?? e.toString();
      if (details.contains('ApiException: 10') ||
          details.contains('ApiException: 10:')) {
        throw const AuthException(
          'Google Sign-In configuration error (10). Verify the app package, '
          'APK signing SHA-1, and Android/Web OAuth clients in Firebase/Google Cloud.',
        );
      }
      throw AuthException(details.isEmpty ? 'Google sign-in failed' : details);
    } catch (e) {
      if (e is AuthException) rethrow;
      throw AuthException(e.toString());
    }
  }

  @override
  Future<AppUser?> signInSilently() async {
    try {
      final account = await _googleSignIn.signInSilently();
      if (account == null) return null;

      final auth = await account.authentication;
      try {
        if (auth.accessToken != null) {
          await _secureStorage.write(
              key: _accessTokenKey, value: auth.accessToken);
        }
        if (auth.idToken != null) {
          await _secureStorage.write(key: _idTokenKey, value: auth.idToken);
        }
      } catch (_) {}

      final firebaseUid = await _signIntoFirebase(auth);

      return AppUser(
        id: account.id,
        displayName: account.displayName ?? account.email.split('@').first,
        email: account.email,
        photoUrl: account.photoUrl,
        provider: 'google',
        createdAt: DateTime.now(),
        firebaseUid: firebaseUid,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await fb_auth.FirebaseAuth.instance.signOut();
    } catch (_) {}
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    try {
      await _secureStorage.delete(key: _accessTokenKey);
      await _secureStorage.delete(key: _idTokenKey);
    } catch (_) {}
  }

  GoogleSignIn get googleSignIn => _googleSignIn;

  Future<bool> requestCalendarScope() async {
    try {
      if (_googleSignIn.currentUser == null) return false;
      return await _googleSignIn.requestScopes([AppConstants.calendarScope]);
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestDriveScope() async {
    try {
      if (_googleSignIn.currentUser == null) return false;
      return await _googleSignIn.requestScopes([AppConstants.driveScope]);
    } catch (_) {
      return false;
    }
  }

  /// Signs into Firebase Auth with Google credentials and returns the Firebase UID.
  /// Returns null if Firebase is not configured or the exchange fails.
  Future<String?> _signIntoFirebase(GoogleSignInAuthentication auth) async {
    try {
      final credential = fb_auth.GoogleAuthProvider.credential(
        accessToken: auth.accessToken,
        idToken: auth.idToken,
      );
      final result =
          await fb_auth.FirebaseAuth.instance.signInWithCredential(credential);
      return result.user?.uid;
    } catch (_) {
      return null;
    }
  }
}
