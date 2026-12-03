import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_theme.dart';

/// Single source of truth for the customer's appearance preferences.
///
/// The controller is deliberately independent from the network layer: the
/// account settings screen persists the choice on the server (`user_settings`)
/// and calls [setTheme] / [setFontSize] here so the change is applied
/// immediately, while the value is also cached locally to survive a cold start
/// before the profile request finishes.
class AppThemeController extends ChangeNotifier {
  AppThemeController._();
  static final AppThemeController instance = AppThemeController._();

  ThemeMode themeMode = ThemeMode.light;

  /// One of: small | default | large | xlarge (see [AppTheme.fontScaleOptions]).
  String fontSize = 'default';

  double get textScale => AppTheme.fontScaleFor(fontSize);

  /// Convenience alias kept for call sites that preview a font size before it
  /// is applied (the canonical table lives in [AppTheme]).
  static double fontScaleFor(String value) => AppTheme.fontScaleFor(value);

  static const _themeCacheKey = 'aurexsafe_customer_theme';
  static const _fontCacheKey = 'aurexsafe_customer_font_size';

  /// Loads the cached preference before the first frame so a dark-mode user
  /// never sees a light flash while the profile request is in flight.
  Future<void> loadCached() async {
    final prefs = await SharedPreferences.getInstance();
    final theme = prefs.getString(_themeCacheKey);
    final font = prefs.getString(_fontCacheKey);
    hydrate(theme: theme, fontSizeValue: font);
  }

  Future<void> _cache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeCacheKey, themePreference);
    await prefs.setString(_fontCacheKey, fontSize);
  }

  void setTheme(String value) {
    final next = switch (value) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
    if (themeMode == next) return;
    themeMode = next;
    notifyListeners();
    _cache();
  }

  /// Kept name-compatible with the previous implementation for callers that
  /// only care about light/dark.
  void setThemeMode(ThemeMode mode) {
    if (themeMode == mode) return;
    themeMode = mode;
    notifyListeners();
    _cache();
  }

  String get themePreference => switch (themeMode) {
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
        ThemeMode.light => 'light',
      };

  void setFontSize(String value) {
    final normalized = AppTheme.fontScaleOptions.containsKey(value) ? value : 'default';
    if (fontSize == normalized) return;
    fontSize = normalized;
    notifyListeners();
    _cache();
  }

  /// Restores a previously persisted preference set without notifying listeners
  /// one by one (used during bootstrap).
  void hydrate({String? theme, String? fontSizeValue}) {
    var changed = false;
    if (theme != null) {
      final next = switch (theme) {
        'dark' => ThemeMode.dark,
        'system' => ThemeMode.system,
        _ => ThemeMode.light,
      };
      if (next != themeMode) {
        themeMode = next;
        changed = true;
      }
    }
    if (fontSizeValue != null && AppTheme.fontScaleOptions.containsKey(fontSizeValue) && fontSizeValue != fontSize) {
      fontSize = fontSizeValue;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  /// Wraps the app so the typography preference is applied globally and stays
  /// composable with the OS accessibility scale (never overriding it outright).
  Widget applyTextScale(BuildContext context, Widget? child) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        textScaler: TextScaler.linear((media.textScaler.scale(14) / 14) * textScale),
      ),
      child: child ?? const SizedBox.shrink(),
    );
  }
}
