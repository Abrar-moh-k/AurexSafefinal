import 'package:flutter/material.dart';

import '../constants/app_constants.dart';

class AppTheme {
  const AppTheme._();

  static const electricViolet = Color(AppColors.electricViolet);
  static const deepIndigo = Color(AppColors.deepIndigo);
  static const executiveNavy = Color(AppColors.executiveNavy);
  static const skyCyan = Color(AppColors.skyCyan);
  static const softLavender = Color(AppColors.softLavender);
  static const warmCanvas = Color(AppColors.warmCanvas);
  static const pureSurface = Color(AppColors.pureSurface);
  static const elevatedTint = Color(AppColors.elevatedTint);
  static const hairlineBorder = Color(AppColors.hairlineBorder);
  static const textPrimary = Color(AppColors.textPrimary);
  static const textSecondary = Color(AppColors.textSecondary);
  static const goldRating = Color(AppColors.goldAccent);

  static const List<String> _fallbackFonts = <String>['Poppins', 'sans-serif'];

  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: electricViolet,
      primaryContainer: softLavender,
      onPrimary: Colors.white,
      secondary: executiveNavy,
      onSecondary: Colors.white,
      tertiary: deepIndigo,
      onTertiary: Colors.white,
      surface: pureSurface,
      onSurface: textPrimary,
      onSurfaceVariant: textSecondary,
      surfaceContainerHighest: elevatedTint,
      outline: hairlineBorder,
      error: Color(AppColors.error),
    );

    final baseText = Typography.material2021().black.apply(
          fontFamily: 'Cairo',
          fontFamilyFallback: _fallbackFonts,
          bodyColor: textPrimary,
          displayColor: textPrimary,
        );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Cairo',
      fontFamilyFallback: _fallbackFonts,
      colorScheme: scheme,
      scaffoldBackgroundColor: warmCanvas,
      textTheme: baseText.copyWith(
        headlineMedium: const TextStyle(
          fontFamily: 'Cairo',
          fontFamilyFallback: _fallbackFonts,
          fontSize: 24,
          fontWeight: FontWeight.w700,
          color: textPrimary,
          height: 1.3,
        ),
        titleLarge: const TextStyle(
          fontFamily: 'Cairo',
          fontFamilyFallback: _fallbackFonts,
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: textPrimary,
          height: 1.35,
        ),
        titleMedium: const TextStyle(
          fontFamily: 'Cairo',
          fontFamilyFallback: _fallbackFonts,
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: textPrimary,
          height: 1.35,
        ),
        bodyLarge: const TextStyle(
          fontFamily: 'Cairo',
          fontFamilyFallback: _fallbackFonts,
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: textPrimary,
          height: 1.5,
        ),
        bodyMedium: const TextStyle(
          fontFamily: 'Cairo',
          fontFamilyFallback: _fallbackFonts,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
          color: textPrimary,
          height: 1.5,
        ),
        bodySmall: const TextStyle(
          fontFamily: 'Cairo',
          fontFamilyFallback: _fallbackFonts,
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: textSecondary,
          height: 1.45,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: pureSurface,
        foregroundColor: textPrimary,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontFamily: 'Cairo',
          fontFamilyFallback: _fallbackFonts,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: pureSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: hairlineBorder),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: electricViolet,
          foregroundColor: Colors.white,
          disabledBackgroundColor: hairlineBorder,
          disabledForegroundColor: textSecondary,
          elevation: 0,
          minimumSize: const Size(88, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(
            fontFamily: 'Cairo',
            fontFamilyFallback: _fallbackFonts,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: deepIndigo,
          foregroundColor: Colors.white,
          minimumSize: const Size(76, 46),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(
            fontFamily: 'Cairo',
            fontFamilyFallback: _fallbackFonts,
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: deepIndigo,
          side: const BorderSide(color: hairlineBorder, width: 1.2),
          backgroundColor: pureSurface,
          minimumSize: const Size(76, 46),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(
            fontFamily: 'Cairo',
            fontFamilyFallback: _fallbackFonts,
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: electricViolet,
          minimumSize: const Size(48, 44),
          textStyle: const TextStyle(
            fontFamily: 'Cairo',
            fontFamilyFallback: _fallbackFonts,
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: pureSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: hairlineBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: hairlineBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: electricViolet, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(AppColors.error)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(AppColors.error), width: 1.6),
        ),
        labelStyle: const TextStyle(color: textSecondary, fontSize: 13.5),
        hintStyle: const TextStyle(color: Color(AppColors.textMuted), fontSize: 13),
        prefixIconColor: textSecondary,
        suffixIconColor: electricViolet,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: elevatedTint,
        selectedColor: softLavender,
        side: const BorderSide(color: hairlineBorder),
        labelStyle: const TextStyle(
          fontFamily: 'Cairo',
          fontFamilyFallback: _fallbackFonts,
          color: textPrimary,
          fontWeight: FontWeight.w600,
          fontSize: 12.5,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: pureSurface,
        selectedItemColor: electricViolet,
        unselectedItemColor: textSecondary,
        type: BottomNavigationBarType.fixed,
        elevation: 8,
        showUnselectedLabels: true,
        selectedLabelStyle: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: pureSurface,
        selectedIconTheme: IconThemeData(color: electricViolet),
        unselectedIconTheme: IconThemeData(color: textSecondary),
        indicatorColor: softLavender,
        selectedLabelTextStyle: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: electricViolet,
        ),
        unselectedLabelTextStyle: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: textSecondary,
        ),
      ),
      tabBarTheme: const TabBarTheme(
        labelColor: electricViolet,
        unselectedLabelColor: textSecondary,
        indicatorColor: electricViolet,
        labelStyle: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700, fontSize: 13.5),
        unselectedLabelStyle: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w600, fontSize: 13),
      ),
      dividerTheme: const DividerThemeData(color: hairlineBorder, thickness: 1, space: 1),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: electricViolet,
        linearTrackColor: softLavender,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: deepIndigo,
        contentTextStyle: const TextStyle(fontFamily: 'Cairo', color: Colors.white, fontSize: 13.5),
        actionTextColor: goldRating,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  static ThemeData dark() => light();
}
