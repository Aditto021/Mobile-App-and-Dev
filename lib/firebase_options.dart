// Firebase settings for the FeriWala project (feriwala-g10-shop), in the
// format `flutterfire configure` writes. These keys identify the app to
// Firebase; they are not secrets — access is controlled by firestore.rules.
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'FeriWala has Firebase settings for Android and the web only.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBNnmHrW71grQ4YXvPt4gEWEOXwPvJihC0',
    appId: '1:1073468852161:web:eb36a8d2d1e0f4c8815140',
    messagingSenderId: '1073468852161',
    projectId: 'feriwala-g10-shop',
    authDomain: 'feriwala-g10-shop.firebaseapp.com',
    storageBucket: 'feriwala-g10-shop.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBOXuBSaDY8UjgqXzXtsqDl5WBvsc_BAOY',
    appId: '1:1073468852161:android:d844e22cf3b3179b815140',
    messagingSenderId: '1073468852161',
    projectId: 'feriwala-g10-shop',
    storageBucket: 'feriwala-g10-shop.firebasestorage.app',
  );
}
