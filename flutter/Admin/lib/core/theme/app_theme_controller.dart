import 'package:flutter/material.dart';

class AppThemeController extends ChangeNotifier {
  AppThemeController._();
  static final AppThemeController instance = AppThemeController._();

  ThemeMode themeMode = ThemeMode.light;

  void setTheme(String value) {
    final next = switch (value) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
    if (themeMode == next) return;
    themeMode = next;
    notifyListeners();
  }
}
