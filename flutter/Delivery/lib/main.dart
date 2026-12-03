import 'package:flutter/material.dart';

import 'app/delivery_app.dart';
import 'core/preferences/app_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Load the cached theme/font-size before the first frame so the app never
  // flashes light mode for a user who chose dark mode.
  await AppPreferences.instance.load();
  runApp(const AurexSafeDeliveryApp());
}
