import 'package:flutter/material.dart';

import '../constants/app_constants.dart';

class AppTheme {
  const AppTheme._();

  // Admin App Identity (matching reference mockup):
  // Light Clean SaaS Control Center (#F6F7FB scaffold, #FFFFFF cards & AppBar,
  // Royal Blue #3259E8 primary, Bright Cyan #1CC8E8 secondary, Periwinkle #DCE3FC bars)
  static final ValueNotifier<ThemeMode> themeModeNotifier = ValueNotifier<ThemeMode>(ThemeMode.light);

  static void toggleThemeMode() {
    themeModeNotifier.value = themeModeNotifier.value == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
  }

  static const royalIndigo = Color(0xFF6E172A);
  static const brightCyan = Color(0xFF9E2A42);
  static const deepCharcoal = Color(0xFF181C2E);
  static const periwinkle = Color(0xFFF9ECEF);
  static const slateGrey = Color(0xFFF6F7FB);
  static const _border = Color(0xFFE6EAF4);
  static const _textPrimary = Color(0xFF181C2E);
  static const _textSecondary = Color(0xFF7B839C);
  static const _error = Color(AppColors.error);

  // Dark Enterprise Slate palette
  static const _darkBg = Color(0xFF11131A);
  static const _darkSurface = Color(0xFF181B24);
  static const _darkCard = Color(0xFF1F2330);
  static const _darkBorder = Color(0xFF2E3446);
  static const _darkTextPrimary = Color(0xFFF3F5FA);
  static const _darkTextSecondary = Color(0xFF9DA5BD);

  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: royalIndigo,
      onPrimary: Colors.white,
      primaryContainer: periwinkle,
      onPrimaryContainer: deepCharcoal,
      secondary: Color(0xFF8B1E34),
      onSecondary: Colors.white,
      secondaryContainer: periwinkle,
      onSecondaryContainer: deepCharcoal,
      surface: Colors.white,
      onSurface: _textPrimary,
      surfaceContainerHighest: slateGrey,
      onSurfaceVariant: _textSecondary,
      outline: _border,
      error: _error,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Poppins',
      colorScheme: scheme,
      scaffoldBackgroundColor: slateGrey,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: _textPrimary,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        surfaceTintColor: Colors.transparent,
        iconTheme: IconThemeData(color: _textPrimary, size: 22),
        titleTextStyle: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: _textPrimary,
        ),
      ),
      drawerTheme: const DrawerThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(right: Radius.circular(18)),
        ),
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: Colors.white,
        indicatorColor: periwinkle,
        selectedIconTheme: IconThemeData(color: royalIndigo, size: 22),
        unselectedIconTheme: IconThemeData(color: _textSecondary, size: 21),
        selectedLabelTextStyle: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: deepCharcoal,
        ),
        unselectedLabelTextStyle: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: _textSecondary,
        ),
      ),
      listTileTheme: ListTileThemeData(
        tileColor: Colors.transparent,
        selectedTileColor: periwinkle,
        selectedColor: royalIndigo,
        textColor: _textPrimary,
        iconColor: royalIndigo,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        minLeadingWidth: 28,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        titleTextStyle: const TextStyle(
          fontFamily: 'Poppins',
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: _textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: _border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        titleTextStyle: const TextStyle(
          fontFamily: 'Poppins',
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: _textPrimary,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: royalIndigo,
          foregroundColor: Colors.white,
          disabledBackgroundColor: _border,
          disabledForegroundColor: _textSecondary,
          elevation: 0,
          minimumSize: const Size(88, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: royalIndigo,
          foregroundColor: Colors.white,
          minimumSize: const Size(72, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: royalIndigo,
          side: const BorderSide(color: royalIndigo),
          minimumSize: const Size(72, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: royalIndigo,
          minimumSize: const Size(44, 44),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: royalIndigo, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _error, width: 1.6),
        ),
        labelStyle: const TextStyle(color: _textSecondary),
        prefixIconColor: royalIndigo,
        suffixIconColor: royalIndigo,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: periwinkle,
        side: const BorderSide(color: _border),
        labelStyle: const TextStyle(
          fontFamily: 'Poppins',
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: _textPrimary,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      dividerTheme: const DividerThemeData(color: _border, thickness: 1, space: 1),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: royalIndigo,
        linearTrackColor: periwinkle,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: deepCharcoal,
        contentTextStyle: const TextStyle(
          fontFamily: 'Poppins',
          color: Colors.white,
          fontSize: 13,
        ),
        actionTextColor: periwinkle,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: Color(0xFFD96B82),
      onPrimary: Colors.white,
      primaryContainer: Color(0xFF4A1320),
      onPrimaryContainer: _darkTextPrimary,
      secondary: royalIndigo,
      onSecondary: Colors.white,
      surface: _darkCard,
      onSurface: _darkTextPrimary,
      surfaceContainerHighest: _darkSurface,
      onSurfaceVariant: _darkTextSecondary,
      outline: _darkBorder,
      error: Color(0xFFFF6B7A),
      onError: _darkBg,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Poppins',
      colorScheme: scheme,
      scaffoldBackgroundColor: _darkBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: _darkSurface,
        foregroundColor: _darkTextPrimary,
        centerTitle: false,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: _darkCard,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: _darkBorder),
        ),
      ),
      dividerTheme: const DividerThemeData(color: _darkBorder, thickness: 1, space: 1),
    );
  }
}
