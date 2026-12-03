import 'package:flutter/material.dart';
import 'package:aurexsafe_customer/aurexsafe_integration_example.dart';
import 'package:aurexsafe_customer/core/localization/app_locale_controller.dart';
import 'package:aurexsafe_customer/core/theme/app_theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppLocaleController.instance.load();
  await AppThemeController.instance.loadCached();
  runApp(const AurexSafeAppExample());
}
