import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not configured for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAioa7tqf9p1J93erCWfiveC3_lOu13sEw',
    appId: '1:877188294175:android:64236f2540df4f9e0e972a',
    messagingSenderId: '877188294175',
    projectId: 'smart-parking-d9ee6',
    authDomain: 'smart-parking-d9ee6.firebaseapp.com',
    storageBucket: 'smart-parking-d9ee6.firebasestorage.app',
    databaseURL: 'https://smart-parking-d9ee6-default-rtdb.asia-southeast1.firebasedatabase.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAioa7tqf9p1J93erCWfiveC3_lOu13sEw',
    appId: '1:877188294175:android:64236f2540df4f9e0e972a',
    messagingSenderId: '877188294175',
    projectId: 'smart-parking-d9ee6',
    storageBucket: 'smart-parking-d9ee6.firebasestorage.app',
    databaseURL: 'https://smart-parking-d9ee6-default-rtdb.asia-southeast1.firebasedatabase.app',
  );
}
