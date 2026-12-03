import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aurexsafe_customer/core/theme/app_theme.dart';
import 'package:aurexsafe_customer/core/theme/app_theme_controller.dart';

void main() {
  group('font size preferences', () {
    test('exposes the four documented options', () {
      expect(AppTheme.fontScaleOptions.keys, containsAll(['small', 'default', 'large', 'xlarge']));
    });

    test('falls back to 1.0 for unknown values', () {
      expect(AppTheme.fontScaleFor('default'), 1.0);
      expect(AppTheme.fontScaleFor('small'), lessThan(1.0));
      expect(AppTheme.fontScaleFor('xlarge'), greaterThan(1.0));
      expect(AppTheme.fontScaleFor('nonsense'), 1.0);
    });

    test('controller alias matches the canonical table', () {
      expect(AppThemeController.fontScaleFor('large'), AppTheme.fontScaleFor('large'));
    });
  });

  group('themes', () {
    test('light and dark are both complete and distinct', () {
      final light = AppTheme.light();
      final dark = AppTheme.dark();

      expect(light.brightness, Brightness.light);
      expect(dark.brightness, Brightness.dark);

      expect(light.colorScheme.surface, isNot(equals(dark.colorScheme.surface)));
      expect(light.scaffoldBackgroundColor, isNot(equals(dark.scaffoldBackgroundColor)));
      expect(light.colorScheme.onSurface, isNot(equals(dark.colorScheme.onSurface)));

      // Critical surfaces must not stay white in dark mode.
      expect(dark.colorScheme.surface, isNot(equals(Colors.white)));
      expect(dark.appBarTheme.backgroundColor, dark.colorScheme.surface);
      expect(dark.dialogTheme.backgroundColor, dark.colorScheme.surface);
      expect(dark.bottomSheetTheme.backgroundColor, dark.colorScheme.surface);
    });

    test('app bar/dialog themes follow the active mode (regression: const bug)', () {
      final light = AppTheme.light();
      expect(light.appBarTheme.backgroundColor, light.colorScheme.surface);
      expect(light.appBarTheme.titleTextStyle?.color, light.colorScheme.onSurface);
    });

    test('typography uses Cairo and the brand primary colour', () {
      final theme = AppTheme.light();
      expect(theme.textTheme.bodyMedium?.fontFamily, 'Cairo');
      expect(theme.textTheme.titleLarge?.fontWeight, FontWeight.w800);
      expect(theme.colorScheme.primary, const Color(0xFFFF6600));
    });

    test('buttons meet the minimum touch target', () {
      final theme = AppTheme.light();
      expect(theme.elevatedButtonTheme.style?.minimumSize?.resolve({})?.height, greaterThanOrEqualTo(48));
      expect(theme.outlinedButtonTheme.style?.minimumSize?.resolve({})?.height, greaterThanOrEqualTo(48));
    });
  });
}
