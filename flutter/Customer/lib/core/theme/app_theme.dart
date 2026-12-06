import 'package:flutter/material.dart';

import '../constants/app_constants.dart';

/// Central design system for the customer app.
///
/// Every colour that changes between light and dark mode is defined **here**
/// and exposed to screens through [AppThemeContext] (`context.appSurface`,
/// `context.appBorder`, ...). No screen should hard-code a neutral colour, so a
/// theme switch is instant and never leaves a white card on a dark canvas.
class AppTheme {
  const AppTheme._();

  // Customer App Identity: E-Commerce Consumer Focus (Vibrant Orange & Soft Peach)
  /// Brand primary from the identity guide (#FF6600).
  static const primaryOrange = Color(0xFFFF6600);
  static const deepOrange = Color(0xFFE05A00);
  static const softPeach = Color(0xFFFFB36B);
  static const peachTint = Color(0xFFFFF3E8);

  // Warm brand background requested by the identity guide.
  static const warmBackground = Color(0xFFFFF5EE);

  /// Light scaffold uses the warm brand background; cards/fields use the
  /// near-white surface token so both identity colours stay in use.
  static const _background = warmBackground;
  static const _surface = Color(0xFFFAFAFC);
  static const _surfaceMuted = Color(0xFFF4F5F8);
  static const _border = Color(0xFFECEEF2);

  static const _textPrimary = Color(0xFF1A1A24);
  static const _textSecondary = Color(0xFF6E7485);

  static const success = Color(0xFF1E9E6A);
  static const warning = Color(0xFFF0A202);
  static const danger = Color(AppColors.error);

  // Dark-mode design tokens (single source of truth — no screen hard-codes
  // dark colours, every surface reads from here through Theme.of(context)).
  static const _darkBackground = Color(0xFF111318);
  static const _darkSurface = Color(0xFF1A1D24);
  static const _darkSurfaceMuted = Color(0xFF22262F);
  static const _darkBorder = Color(0xFF2E333D);
  static const _darkTextPrimary = Color(0xFFF2F4F8);
  static const _darkTextSecondary = Color(0xFFA7AFBE);
  static const _darkPrimary = Color(0xFFFF8B3D);

  /// Font-size preference applied app-wide through `MediaQuery.textScaler`.
  /// Kept here (and in [AppThemeController]) so it survives restarts and is
  /// composable with the operating-system text scale instead of fighting it.
  static const Map<String, double> fontScaleOptions = {
    'small': 0.9,
    'default': 1.0,
    'large': 1.15,
    'xlarge': 1.3,
  };

  static double fontScaleFor(String value) => fontScaleOptions[value] ?? 1.0;

  /// Spacing scale (4 / 8 / 12 / 16 / 20 / 24 / 28 / 32).
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 12;
  static const double spaceLg = 16;
  static const double spaceXl = 20;
  static const double space2xl = 24;
  static const double space3xl = 32;

  /// Minimum touch target for interactive elements.
  static const double minTapTarget = 48;

  static ThemeData light() => _build(
        brightness: Brightness.light,
        background: _background,
        surface: _surface,
        surfaceMuted: _surfaceMuted,
        border: _border,
      );

  static ThemeData dark() => _build(
        brightness: Brightness.dark,
        background: _darkBackground,
        surface: _darkSurface,
        surfaceMuted: _darkSurfaceMuted,
        border: _darkBorder,
      );

  static ThemeData _build({
    required Brightness brightness,
    required Color background,
    required Color surface,
    required Color surfaceMuted,
    required Color border,
  }) {
    final isDark = brightness == Brightness.dark;
    final basePrimary = isDark ? _darkPrimary : primaryOrange;
    final textPrimary = isDark ? _darkTextPrimary : _textPrimary;
    final textSecondary = isDark ? _darkTextSecondary : _textSecondary;

    final scheme = ColorScheme(
      brightness: brightness,
      primary: basePrimary,
      onPrimary: Colors.white,
      primaryContainer: isDark ? const Color(0xFF3A2A1D) : peachTint,
      onPrimaryContainer: isDark ? const Color(0xFFFFD9BC) : const Color(0xFF5C2A00),
      secondary: isDark ? const Color(0xFFE8A56A) : softPeach,
      onSecondary: isDark ? const Color(0xFF2B1600) : _textPrimary,
      secondaryContainer: isDark ? const Color(0xFF43301F) : const Color(0xFFFFE7D3),
      onSecondaryContainer: isDark ? const Color(0xFFFFDFC4) : const Color(0xFF4A2400),
      tertiary: isDark ? const Color(0xFF9BC8B4) : const Color(0xFFB8E3D0),
      onTertiary: isDark ? const Color(0xFF12241D) : const Color(0xFF0B2A20),
      surface: surface,
      onSurface: textPrimary,
      onSurfaceVariant: textSecondary,
      outline: border,
      outlineVariant: border,
      error: danger,
      onError: Colors.white,
      errorContainer: isDark ? const Color(0xFF4A1F23) : const Color(0xFFFDECEE),
      onErrorContainer: isDark ? const Color(0xFFFFD9DC) : const Color(0xFF6B1220),
      shadow: isDark ? Colors.black : const Color(0x1A000000),
      scrim: Colors.black,
      inverseSurface: isDark ? _surface : _darkSurface,
      onInverseSurface: isDark ? _textPrimary : _darkTextPrimary,
      inversePrimary: isDark ? primaryOrange : _darkPrimary,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: 'Cairo',
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      canvasColor: surface,
      dividerColor: border,
      hintColor: textSecondary,
      disabledColor: textSecondary.withOpacity(0.5),
    );

    return base.copyWith(
      textTheme: _textTheme(base.textTheme, textPrimary, textSecondary),
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: textPrimary, size: 22),
        actionsIconTheme: IconThemeData(color: textPrimary, size: 22),
        titleTextStyle: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 19,
          fontWeight: FontWeight.w800,
          color: textPrimary,
        ),
        toolbarHeight: 60,
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: border),
        ),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: basePrimary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: surfaceMuted,
          disabledForegroundColor: textSecondary,
          elevation: 0,
          minimumSize: const Size(88, 52),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          textStyle: const TextStyle(
            fontFamily: 'Cairo',
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: basePrimary,
          foregroundColor: Colors.white,
          minimumSize: const Size(88, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
            fontFamily: 'Cairo',
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: basePrimary,
          side: BorderSide(color: basePrimary, width: 1.3),
          minimumSize: const Size(88, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
            fontFamily: 'Cairo',
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: basePrimary,
          minimumSize: const Size(48, 48),
          textStyle: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(AppTheme.minTapTarget, AppTheme.minTapTarget)),
          iconSize: const WidgetStatePropertyAll(22),
          padding: const WidgetStatePropertyAll(EdgeInsets.all(12)),
          mouseCursor: const WidgetStatePropertyAll(SystemMouseCursors.click),
          foregroundColor: WidgetStatePropertyAll(textPrimary),
          overlayColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.hovered)) return basePrimary.withOpacity(0.08);
            if (states.contains(WidgetState.pressed)) return basePrimary.withOpacity(0.14);
            return null;
          }),
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? _darkSurfaceMuted : surface,
        hintStyle: TextStyle(color: textSecondary, fontFamily: 'Cairo', fontSize: 14),
        labelStyle: TextStyle(color: textSecondary, fontFamily: 'Cairo'),
        floatingLabelStyle: TextStyle(color: basePrimary, fontFamily: 'Cairo', fontWeight: FontWeight.w600),
        helperStyle: TextStyle(color: textSecondary, fontFamily: 'Cairo', fontSize: 12),
        errorStyle: TextStyle(color: danger, fontFamily: 'Cairo', fontSize: 12),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: basePrimary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: danger, width: 1.6),
        ),
        prefixIconColor: textSecondary,
        suffixIconColor: textSecondary,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: isDark ? const Color(0xFF43301F) : peachTint,
        side: BorderSide(color: border),
        labelStyle: TextStyle(color: textPrimary, fontFamily: 'Cairo', fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: textSecondary,
        textColor: textPrimary,
        subtitleTextStyle: TextStyle(color: textSecondary, fontFamily: 'Cairo', fontSize: 12),
        titleTextStyle: TextStyle(color: textPrimary, fontFamily: 'Cairo', fontWeight: FontWeight.w700, fontSize: 14),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        titleTextStyle: TextStyle(color: textPrimary, fontFamily: 'Cairo', fontWeight: FontWeight.w800, fontSize: 18),
        contentTextStyle: TextStyle(color: textSecondary, fontFamily: 'Cairo', fontSize: 14, height: 1.6),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: surface,
        modalBarrierColor: Colors.black.withOpacity(isDark ? 0.6 : 0.35),
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        showDragHandle: true,
        dragHandleColor: border,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        textStyle: TextStyle(color: textPrimary, fontFamily: 'Cairo', fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: border)),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        textStyle: TextStyle(color: textPrimary, fontFamily: 'Cairo', fontSize: 14),
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(surface),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: border)),
          ),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: basePrimary,
        unselectedLabelColor: textSecondary,
        indicatorColor: basePrimary,
        labelStyle: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700, fontSize: 14),
        unselectedLabelStyle: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w600, fontSize: 14),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return basePrimary;
          return isDark ? _darkTextSecondary : Colors.white;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return basePrimary.withOpacity(0.35);
          return surfaceMuted;
        }),
        trackOutlineColor: WidgetStatePropertyAll(border),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return basePrimary;
          return textSecondary;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return basePrimary;
          return Colors.transparent;
        }),
        checkColor: const WidgetStatePropertyAll(Colors.white),
        side: BorderSide(color: border, width: 1.6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: basePrimary,
        linearTrackColor: surfaceMuted,
        circularTrackColor: surfaceMuted,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? _darkSurfaceMuted : const Color(0xFF23262F),
        contentTextStyle: const TextStyle(color: Colors.white, fontFamily: 'Cairo', fontSize: 13.5),
        actionTextColor: isDark ? const Color(0xFFE8A56A) : softPeach,
        behavior: SnackBarBehavior.floating,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: isDark ? _darkSurfaceMuted : const Color(0xFF23262F),
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: const TextStyle(color: Colors.white, fontFamily: 'Cairo', fontSize: 12),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: isDark ? const Color(0xFF43301F) : peachTint,
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(fontFamily: 'Cairo', fontSize: 11.5, fontWeight: FontWeight.w700, color: textPrimary),
        ),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return IconThemeData(color: basePrimary, size: 24);
          return IconThemeData(color: textSecondary, size: 23);
        }),
        elevation: 0,
        height: 68,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: surface,
        selectedItemColor: basePrimary,
        unselectedItemColor: textSecondary,
        selectedLabelStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 11.5, fontWeight: FontWeight.w700),
        unselectedLabelStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 11.5),
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      badgeTheme: BadgeThemeData(
        backgroundColor: danger,
        textColor: Colors.white,
        textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 10, fontWeight: FontWeight.w700),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }

  static TextTheme _textTheme(TextTheme base, Color primary, Color secondary) {
    TextStyle style(double size, FontWeight weight, {double height = 1.45}) => TextStyle(
          fontFamily: 'Cairo',
          fontSize: size,
          fontWeight: weight,
          height: height,
          color: primary,
        );

    return base.copyWith(
      displayLarge: style(30, FontWeight.w800),
      displayMedium: style(26, FontWeight.w800),
      displaySmall: style(24, FontWeight.w800),
      headlineLarge: style(22, FontWeight.w800),
      headlineMedium: style(20, FontWeight.w800),
      headlineSmall: style(18, FontWeight.w800),
      titleLarge: style(18, FontWeight.w800),
      titleMedium: style(16, FontWeight.w700),
      titleSmall: style(14, FontWeight.w700),
      bodyLarge: style(15, FontWeight.w500, height: 1.6),
      bodyMedium: style(14, FontWeight.w500, height: 1.6),
      bodySmall: style(12, FontWeight.w500, height: 1.5).copyWith(color: secondary),
      labelLarge: style(14, FontWeight.w700),
      labelMedium: style(12.5, FontWeight.w600),
      labelSmall: style(11, FontWeight.w600).copyWith(color: secondary),
    );
  }
}

/// Semantic, theme-aware colours for screens.
///
/// Usage: `final c = context.appColors;` then `color: c.surface`.
extension AppThemeContext on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;

  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;

  /// Card / sheet / field background.
  Color get appSurface => Theme.of(this).colorScheme.surface;

  /// Slightly tinted surface (empty states, chips, disabled fills).
  ///
  /// Derived from the real surface so it is correct in both modes without
  /// depending on newer [ColorScheme] members.
  Color get appSurfaceMuted => Color.alphaBlend(
        (isDarkMode ? Colors.white : Colors.black).withOpacity(isDarkMode ? 0.06 : 0.035),
        Theme.of(this).colorScheme.surface,
      );

  /// Hairline border used by all cards.
  Color get appBorder => Theme.of(this).colorScheme.outline;

  Color get appTextPrimary => Theme.of(this).colorScheme.onSurface;

  Color get appTextSecondary => Theme.of(this).colorScheme.onSurfaceVariant;

  Color get appPrimary => Theme.of(this).colorScheme.primary;

  Color get appDanger => Theme.of(this).colorScheme.error;

  Color get appSuccess => AppTheme.success;

  /// Soft brand tint that works in both modes.
  Color get appBrandTint => Theme.of(this).colorScheme.primary.withOpacity(isDarkMode ? 0.16 : 0.09);
}
