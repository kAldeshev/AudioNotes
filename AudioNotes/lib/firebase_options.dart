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
    apiKey: 'REPLACE_WITH_YOUR_FIREBASE_API_KEY',
    appId: '1:000000000000:android:0000000000000000000000',
    messagingSenderId: '000000000000',
    projectId: 'your-firebase-project-id',
    storageBucket: 'your-firebase-project-id.appspot.com',
  );
}
