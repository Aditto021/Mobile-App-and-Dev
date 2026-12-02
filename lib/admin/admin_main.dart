/// MODULE: Admin dashboard entry point — a separate web app for the shop
/// team (orders, products, customers, admins), built with
///   flutter build web -t lib/admin/admin_main.dart -o build/admin
/// and served from Firebase Hosting. It shares models, theme and the
/// Firebase project with the shopping app.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../firebase_options.dart';
import 'admin_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // The dashboard always wants live data, not a stale browser cache.
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: false,
  );
  // The dashboard keeps the dark look.
  lightMode.value = false;
  runApp(const AdminApp());
}
