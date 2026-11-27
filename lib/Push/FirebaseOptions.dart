// Firebase configuration for the Quincy app.
// Replace every 'YOUR_...' value with the values from your Firebase project
// (Firebase Console → Project settings → Your apps), or from
// android/app/google-services.json and ios/Runner/GoogleService-Info.plist.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'DefaultFirebaseOptions have not been configured for web.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  // ---- Android (from android/app/google-services.json) ----
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'YOUR_ANDROID_API_KEY',            // client[0].api_key[0].current_key
    appId: 'YOUR_ANDROID_APP_ID',              // client[0].client_info.mobilesdk_app_id  e.g. 1:1234567890:android:abc123
    messagingSenderId: 'YOUR_SENDER_ID',       // project_info.project_number
    projectId: 'YOUR_PROJECT_ID',              // project_info.project_id
    storageBucket: 'YOUR_PROJECT_ID.appspot.com', // project_info.storage_bucket
  );

  // ---- iOS (from ios/Runner/GoogleService-Info.plist) ----
    static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyA8SSqecu_NH71r6Us53V_wP1tY0KFGrpA',
    appId: '1:196634780892:ios:276a98ecfccd4458984019',
    messagingSenderId: '196634780892',
    projectId: 'quincy-a4bc9',
    storageBucket: 'quincy-a4bc9.firebasestorage.app',
    databaseURL: 'https://quincy-a4bc9-default-rtdb.firebaseio.com',
    iosBundleId: 'com.i2g.QuincyTest',
  );
}