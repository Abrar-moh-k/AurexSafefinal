import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Client-side preference cache for the Delivery app.
///
/// Server-side truth lives in `user_settings`; this cache exists only so the
/// theme and typography are correct on the very first frame after a cold start,
/// before the profile request returns.
class AppPreferences extends ChangeNotifier {
  AppPreferences._();
  static final AppPreferences instance = AppPreferences._();

  static const _themeKey = 'aurexsafe_delivery_theme';
  static const _fontKey = 'aurexsafe_delivery_font_size';
  static const _notificationsKey = 'aurexsafe_delivery_notifications';

  ThemeMode themeMode = ThemeMode.light;
  String fontSize = 'default';
  bool notificationsEnabled = true;

  static const Map<String, double> fontScales = <String, double>{
    'small': 0.9,
    'default': 1.0,
    'large': 1.15,
    'xlarge': 1.3,
  };

  double get textScale => fontScales[fontSize] ?? 1.0;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    themeMode = switch (prefs.getString(_themeKey)) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
    final storedFont = prefs.getString(_fontKey);
    if (storedFont != null && fontScales.containsKey(storedFont)) {
      fontSize = storedFont;
    }
    notificationsEnabled = prefs.getBool(_notificationsKey) ?? true;
    notifyListeners();
  }

  Future<void> setTheme(String value) async {
    final next = switch (value) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
    if (themeMode == next) return;
    themeMode = next;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeKey, value);
  }

  String get themePreference => switch (themeMode) {
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
        ThemeMode.light => 'light',
      };

  Future<void> setFontSize(String value) async {
    final normalized = fontScales.containsKey(value) ? value : 'default';
    if (fontSize == normalized) return;
    fontSize = normalized;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_fontKey, normalized);
  }

  Future<void> setNotificationsEnabled(bool value) async {
    if (notificationsEnabled == value) return;
    notificationsEnabled = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_notificationsKey, value);
  }

  /// Applies the typography preference on top of the OS scale so both are
  /// respected and the layout never fights the user's accessibility setting.
  Widget applyTextScale(BuildContext context, Widget? child) {
    final media = MediaQuery.of(context);
    final osScale = media.textScaler.scale(14) / 14;
    return MediaQuery(
      data: media.copyWith(textScaler: TextScaler.linear(osScale * textScale)),
      child: child ?? const SizedBox.shrink(),
    );
  }
}
