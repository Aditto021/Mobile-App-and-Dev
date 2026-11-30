/// MODULE: Backend setup — picks the backend this build talks to and starts
/// it before the first screen.
///
///   flutter run                          Firebase (the default)
///   flutter run --dart-define=BACKEND=rest   the self-hosted Dart server
///                                        (address from API_URL)
///   flutter run --dart-define=BACKEND=off    no backend: works on the phone
///
/// If Firebase cannot start, the app falls back to the REST server when one
/// is configured, and otherwise runs on the phone only.
///
/// Contains: BackendSetup.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../data/api/shop_api.dart';
import '../../data/firebase/firebase_shop_api.dart';
import '../../firebase_options.dart';

abstract final class BackendSetup {
  static const choice = String.fromEnvironment(
    'BACKEND',
    defaultValue: 'firebase',
  );

  /// Name of the backend in use, shown on the Account screen.
  static String active = 'none';

  static Future<ShopBackend?> start() async {
    switch (choice) {
      case 'off':
        return null;
      case 'rest':
        return _rest();
    }
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      // Keep a copy of the data on the device so the app works offline
      // and syncs when the connection returns.
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
      );
      active = 'firebase';
      return FirebaseShopApi();
    } catch (e) {
      debugPrint('Firebase did not start ($e); using the fallback backend.');
      return _rest();
    }
  }

  static ShopBackend? _rest() {
    final api = ShopApi.fromConfig();
    active = api == null ? 'none' : 'rest';
    return api;
  }
}
