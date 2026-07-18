// PLACEHOLDER — replace by running: dart pub global activate flutterfire_cli && flutterfire configure
//
// Setup steps:
//   1. Create a Firebase project at https://console.firebase.google.com
//   2. Add Android app with package name: com.audionotes.audio_notes
//   3. Enable Firestore (Native mode) and Authentication → Google sign-in
//   4. Run: flutterfire configure
//      This regenerates this file AND android/app/google-services.json with real values.
//   5. Deploy firestore.rules from the project root.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return android;
    }
    throw UnsupportedError(
      'DefaultFirebaseOptions are not configured for this platform. '
      'Run flutterfire configure to generate the correct configuration.',
    );
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBxfE0ec3zB4fzO8tCxe4c8q1x5yhp-b6A',
    appId: '1:45235317547:android:9871e0723bd788da98f36e',
    messagingSenderId: '45235317547',
    projectId: 'audionotes-c53e1',
    storageBucket: 'audionotes-c53e1.firebasestorage.app',
  );
}
