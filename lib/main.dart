/// MODULE: Entry point — sets up the phone status bar and orientation,
/// starts the backend (Firebase by default, see backend_setup.dart),
/// creates the app state (Shop) and starts the app.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'core/services/backend_setup.dart';
import 'core/theme/app_theme.dart';
import 'core/services/display_performance_service.dart';
import 'data/state/shop_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // Dark bar icons for the light (default) look; the app root switches them
  // with the theme.
  SystemChrome.setSystemUIOverlayStyle(AppTheme.systemBars);
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => DisplayPerformance.configure(),
  );
  final backend = await BackendSetup.start();
  runApp(
    ChangeNotifierProvider(
      create: (_) => Shop(api: backend)..load(),
      child: const ShopApp(),
    ),
  );
}
