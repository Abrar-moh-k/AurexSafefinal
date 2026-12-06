import 'package:flutter/material.dart';

import '../constants/app_constants.dart';
import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

/// AurexSafe Delivery unified design tokens & theme engine.
/// Provides `AppTheme` + `AppPalette` (used across all extended operational screens)
/// alongside `AurexDeliveryTheme` + `AppThemeTokens` (used across upgraded core screens).
class AppTheme {
  const AppTheme._();

  // Brand colours (Matte Charcoal, Soft Lilac, Pale Lavender, Mint Green, Pure White)
  static const matteCharcoal = Color(AppConstants.primaryColorValue); // #262629
  static const softLilac = Color(AppConstants.goldColorValue); // #D6CCFA
  static const paleLavender = Color(AppConstants.paleLavenderValue); // #EEEAFC
  static const mintGreen = Color(AppConstants.mintGreenValue); // #B6F2CF
  static const pureWhite = Color(AppConstants.offWhiteValue);

  static const borderSoft = AppColors.borderLight;
  static const inkMuted = AppColors.textSecondary;
  static const danger = AppColors.danger;
  static const dangerTint = AppColors.dangerBg;
  static const warning = AppColors.warning;
  static const warningTint = AppColors.warningBg;

  static const darkBackground = AppColors.darkBackground;
  static const darkSurface = AppColors.darkSurface;
  static const darkSurfaceAlt = AppColors.darkSurfaceAlt;
  static const darkBorder = AppColors.darkBorder;
  static const darkText = AppColors.darkTextPrimary;
  static const darkMuted = AppColors.darkTextSecondary;

  // Spacing scale (4/8/12/16/20/24/32)
  static const double s4 = AppSpacing.xxs;
  static const double s8 = AppSpacing.xs;
  static const double s12 = AppSpacing.sm;
  static const double s16 = AppSpacing.md;
  static const double s20 = AppSpacing.lg;
  static const double s24 = AppSpacing.xl;
  static const double s32 = AppSpacing.xxl;

  static const EdgeInsets screenPadding = EdgeInsets.symmetric(horizontal: s16);
  static const SizedBox gap8 = SizedBox(height: s8);
  static const SizedBox gap12 = SizedBox(height: s12);
  static const SizedBox gap16 = SizedBox(height: s16);
  static const SizedBox gap24 = SizedBox(height: s24);

  // Radii & heights
  static const double fieldRadius = AppSpacing.fieldRadius;
  static const double cardRadius = AppSpacing.cardRadius;
  static const double buttonRadius = AppSpacing.buttonRadius;
  static const double controlHeight = AppSpacing.inputHeight;
  static const double secondaryControlHeight = AppSpacing.secondaryButtonHeight;

  // Text styles
  static const TextStyle screenTitle =
      TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1.3);
  static const TextStyle sectionTitle =
      TextStyle(fontSize: 18, fontWeight: FontWeight.w700, height: 1.3);
  static const TextStyle cardTitle =
      TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, height: 1.35);
  static const TextStyle body = TextStyle(fontSize: 14, height: 1.5);
  static const TextStyle secondary = TextStyle(fontSize: 12.5, height: 1.45);
  static const TextStyle caption = TextStyle(fontSize: 11.5, height: 1.4);

  static ThemeData light() => AurexDeliveryTheme.light();
  static ThemeData dark() => AurexDeliveryTheme.dark();
}

class AppPalette {
  const AppPalette._();

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;
  static Color surface(BuildContext context) =>
      Theme.of(context).colorScheme.surface;
  static Color surfaceAlt(BuildContext context) =>
      isDark(context) ? AppTheme.darkSurfaceAlt : AppTheme.paleLavender;
  static Color border(BuildContext context) =>
      isDark(context) ? AppTheme.darkBorder : AppTheme.borderSoft;
  static Color textPrimary(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface;
  static Color textMuted(BuildContext context) =>
      Theme.of(context).colorScheme.onSurfaceVariant;
  static Color primary(BuildContext context) =>
      Theme.of(context).colorScheme.primary;

  static Color statusColor(BuildContext context, String status) {
    switch (status) {
      case 'delivered':
      case 'completed':
      case 'approved':
      case 'paid':
      case 'active':
        return AppColors.success;
      case 'failed':
      case 'rejected':
      case 'cancelled':
      case 'suspended':
      case 'returned':
        return AppColors.danger;
      case 'arrived':
      case 'out_for_delivery':
      case 'in_progress':
      case 'processing':
        return AppColors.lilacDeep;
      default:
        return AppColors.warning;
    }
  }

  static Color statusTint(BuildContext context, String status) {
    final color = statusColor(context, status);
    return color.withOpacity(isDark(context) ? 0.18 : 0.12);
  }
}

class AurexDeliveryTheme {
  static const Color primary = AppColors.matteCharcoal;
  static const Color primaryDark = AppColors.charcoalDeep;
  static const Color secondary = AppColors.softLilac;
  static const Color accentMint = AppColors.mintGreen;
  static const Color accentLilac = AppColors.lightLilac;
  static const Color accent = AppColors.lilacDeep;

  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.matteCharcoal,
      onPrimary: AppColors.pureWhite,
      primaryContainer: AppColors.lightLilac,
      onPrimaryContainer: AppColors.matteCharcoal,
      secondary: AppColors.softLilac,
      onSecondary: AppColors.matteCharcoal,
      secondaryContainer: AppColors.lightLilac,
      onSecondaryContainer: AppColors.matteCharcoal,
      tertiary: AppColors.mintGreen,
      onTertiary: AppColors.matteCharcoal,
      surface: AppColors.pureWhite,
      onSurface: AppColors.textPrimary,
      onSurfaceVariant: AppColors.textSecondary,
      outline: AppColors.borderLight,
      error: AppColors.danger,
      onError: AppColors.pureWhite,
    );

    final textTheme = AppTypography.buildTextTheme(
        AppColors.textPrimary, AppColors.textSecondary);

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: AppTypography.fontFamily,
      textTheme: textTheme,
      scaffoldBackgroundColor: AppColors.offWhite,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.matteCharcoal,
        foregroundColor: AppColors.pureWhite,
        elevation: 0,
        centerTitle: false,
        titleTextStyle:
            textTheme.titleLarge?.copyWith(color: AppColors.pureWhite),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: AppColors.pureWhite,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          side: const BorderSide(color: AppColors.borderLight),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.pureWhite,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        constraints: const BoxConstraints(minHeight: AppSpacing.inputHeight),
        hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13.5),
        labelStyle: const TextStyle(
            color: AppColors.textSecondary, fontWeight: FontWeight.w600),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.fieldRadius),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.fieldRadius),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.fieldRadius),
          borderSide:
              const BorderSide(color: AppColors.matteCharcoal, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.fieldRadius),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.4),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.matteCharcoal,
          foregroundColor: AppColors.pureWhite,
          minimumSize: const Size(0, AppSpacing.primaryButtonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          elevation: 0,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.buttonRadius)),
          textStyle: const TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 15,
              fontWeight: FontWeight.w700),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.matteCharcoal,
          foregroundColor: AppColors.pureWhite,
          minimumSize: const Size(0, AppSpacing.primaryButtonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.buttonRadius)),
          textStyle: const TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 15,
              fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.matteCharcoal,
          minimumSize: const Size(0, AppSpacing.secondaryButtonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: const BorderSide(color: AppColors.borderLight, width: 1.2),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.buttonRadius)),
          textStyle: const TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 14,
              fontWeight: FontWeight.w600),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.pureWhite,
        indicatorColor: AppColors.softLilac,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.matteCharcoal : AppColors.textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? AppColors.matteCharcoal : AppColors.textSecondary,
            size: 22,
          );
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.lightLilac,
        selectedColor: AppColors.matteCharcoal,
        labelStyle: const TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontSize: 12.5,
            fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.pillRadius)),
        side: BorderSide.none,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.matteCharcoal,
        contentTextStyle: const TextStyle(
            color: AppColors.pureWhite, fontFamily: AppTypography.fontFamily),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme:
          const DividerThemeData(color: AppColors.borderLight, thickness: 1),
      extensions: const [
        AppThemeTokens(
          surfaceSubtle: AppColors.lightLilac,
          borderSubtle: AppColors.borderLight,
          mutedText: AppColors.textSecondary,
          success: AppColors.success,
          successSurface: AppColors.mintGreen,
          warning: AppColors.warning,
          warningSurface: AppColors.warningBg,
          danger: AppColors.danger,
          dangerSurface: AppColors.dangerBg,
          info: AppColors.lilacDeep,
          infoSurface: AppColors.lightLilac,
          cardRadius: AppSpacing.cardRadius,
          heroStart: AppColors.matteCharcoal,
          heroEnd: Color(0xFF3A364B),
          accentChipBg: AppColors.softLilac,
          accentChipFg: AppColors.matteCharcoal,
        ),
      ],
    );
  }

  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppColors.softLilac,
      onPrimary: AppColors.matteCharcoal,
      primaryContainer: AppColors.charcoalElevated,
      onPrimaryContainer: AppColors.lightLilac,
      secondary: AppColors.mintGreen,
      onSecondary: AppColors.matteCharcoal,
      secondaryContainer: Color(0xFF1F3B2E),
      onSecondaryContainer: AppColors.mintGreen,
      tertiary: AppColors.mintGreen,
      onTertiary: AppColors.matteCharcoal,
      surface: AppColors.darkSurface,
      onSurface: AppColors.darkTextPrimary,
      onSurfaceVariant: AppColors.darkTextSecondary,
      outline: AppColors.darkBorder,
      error: Color(0xFFFCA5A5),
      onError: AppColors.charcoalDeep,
    );

    final textTheme = AppTypography.buildTextTheme(
        AppColors.darkTextPrimary, AppColors.darkTextSecondary);

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: AppTypography.fontFamily,
      textTheme: textTheme,
      scaffoldBackgroundColor: AppColors.darkBackground,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.darkSurface,
        foregroundColor: AppColors.darkTextPrimary,
        elevation: 0,
        centerTitle: false,
        titleTextStyle:
            textTheme.titleLarge?.copyWith(color: AppColors.darkTextPrimary),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: AppColors.darkSurface,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          side: const BorderSide(color: AppColors.darkBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkSurfaceAlt,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        constraints: const BoxConstraints(minHeight: AppSpacing.inputHeight),
        hintStyle:
            const TextStyle(color: AppColors.darkTextSecondary, fontSize: 13.5),
        labelStyle: const TextStyle(
            color: AppColors.darkTextSecondary, fontWeight: FontWeight.w600),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.fieldRadius),
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.fieldRadius),
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.fieldRadius),
          borderSide: const BorderSide(color: AppColors.softLilac, width: 1.6),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.softLilac,
          foregroundColor: AppColors.matteCharcoal,
          minimumSize: const Size(0, AppSpacing.primaryButtonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          elevation: 0,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.buttonRadius)),
          textStyle: const TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 15,
              fontWeight: FontWeight.w700),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.softLilac,
          foregroundColor: AppColors.matteCharcoal,
          minimumSize: const Size(0, AppSpacing.primaryButtonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.buttonRadius)),
          textStyle: const TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 15,
              fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.softLilac,
          minimumSize: const Size(0, AppSpacing.secondaryButtonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: const BorderSide(color: AppColors.darkBorder),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.buttonRadius)),
          textStyle: const TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 14,
              fontWeight: FontWeight.w600),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.darkSurface,
        indicatorColor: AppColors.softLilac.withOpacity(0.2),
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.softLilac : AppColors.darkTextSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? AppColors.softLilac : AppColors.darkTextSecondary,
            size: 22,
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.charcoalElevated,
        contentTextStyle: const TextStyle(
            color: AppColors.darkTextPrimary,
            fontFamily: AppTypography.fontFamily),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme:
          const DividerThemeData(color: AppColors.darkBorder, thickness: 1),
      extensions: const [
        AppThemeTokens(
          surfaceSubtle: AppColors.darkSurfaceAlt,
          borderSubtle: AppColors.darkBorder,
          mutedText: AppColors.darkTextSecondary,
          success: AppColors.mintGreen,
          successSurface: Color(0xFF173628),
          warning: Color(0xFFFBBF24),
          warningSurface: Color(0xFF3A2D12),
          danger: Color(0xFFFCA5A5),
          dangerSurface: Color(0xFF3F1D21),
          info: AppColors.softLilac,
          infoSurface: Color(0xFF2B2542),
          cardRadius: AppSpacing.cardRadius,
          heroStart: AppColors.darkSurface,
          heroEnd: Color(0xFF2F2A42),
          accentChipBg: Color(0xFF2D2842),
          accentChipFg: AppColors.softLilac,
        ),
      ],
    );
  }
}

class AppThemeTokens extends ThemeExtension<AppThemeTokens> {
  const AppThemeTokens({
    required this.surfaceSubtle,
    required this.borderSubtle,
    required this.mutedText,
    required this.success,
    required this.successSurface,
    required this.warning,
    required this.warningSurface,
    required this.danger,
    required this.dangerSurface,
    required this.info,
    required this.infoSurface,
    required this.cardRadius,
    required this.heroStart,
    required this.heroEnd,
    required this.accentChipBg,
    required this.accentChipFg,
  });

  final Color surfaceSubtle;
  final Color borderSubtle;
  final Color mutedText;
  final Color success;
  final Color successSurface;
  final Color warning;
  final Color warningSurface;
  final Color danger;
  final Color dangerSurface;
  final Color info;
  final Color infoSurface;
  final double cardRadius;
  final Color heroStart;
  final Color heroEnd;
  final Color accentChipBg;
  final Color accentChipFg;

  static AppThemeTokens of(BuildContext context) =>
      Theme.of(context).extension<AppThemeTokens>() ??
      AurexDeliveryTheme.light().extension<AppThemeTokens>()!;

  @override
  AppThemeTokens copyWith({
    Color? surfaceSubtle,
    Color? borderSubtle,
    Color? mutedText,
    Color? success,
    Color? successSurface,
    Color? warning,
    Color? warningSurface,
    Color? danger,
    Color? dangerSurface,
    Color? info,
    Color? infoSurface,
    double? cardRadius,
    Color? heroStart,
    Color? heroEnd,
    Color? accentChipBg,
    Color? accentChipFg,
  }) =>
      AppThemeTokens(
        surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
        borderSubtle: borderSubtle ?? this.borderSubtle,
        mutedText: mutedText ?? this.mutedText,
        success: success ?? this.success,
        successSurface: successSurface ?? this.successSurface,
        warning: warning ?? this.warning,
        warningSurface: warningSurface ?? this.warningSurface,
        danger: danger ?? this.danger,
        dangerSurface: dangerSurface ?? this.dangerSurface,
        info: info ?? this.info,
        infoSurface: infoSurface ?? this.infoSurface,
        cardRadius: cardRadius ?? this.cardRadius,
        heroStart: heroStart ?? this.heroStart,
        heroEnd: heroEnd ?? this.heroEnd,
        accentChipBg: accentChipBg ?? this.accentChipBg,
        accentChipFg: accentChipFg ?? this.accentChipFg,
      );

  @override
  AppThemeTokens lerp(ThemeExtension<AppThemeTokens>? other, double t) {
    if (other is! AppThemeTokens) return this;
    return AppThemeTokens(
      surfaceSubtle:
          Color.lerp(surfaceSubtle, other.surfaceSubtle, t) ?? surfaceSubtle,
      borderSubtle:
          Color.lerp(borderSubtle, other.borderSubtle, t) ?? borderSubtle,
      mutedText: Color.lerp(mutedText, other.mutedText, t) ?? mutedText,
      success: Color.lerp(success, other.success, t) ?? success,
      successSurface:
          Color.lerp(successSurface, other.successSurface, t) ?? successSurface,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      warningSurface:
          Color.lerp(warningSurface, other.warningSurface, t) ?? warningSurface,
      danger: Color.lerp(danger, other.danger, t) ?? danger,
      dangerSurface:
          Color.lerp(dangerSurface, other.dangerSurface, t) ?? dangerSurface,
      info: Color.lerp(info, other.info, t) ?? info,
      infoSurface: Color.lerp(infoSurface, other.infoSurface, t) ?? infoSurface,
      cardRadius: cardRadius,
      heroStart: Color.lerp(heroStart, other.heroStart, t) ?? heroStart,
      heroEnd: Color.lerp(heroEnd, other.heroEnd, t) ?? heroEnd,
      accentChipBg:
          Color.lerp(accentChipBg, other.accentChipBg, t) ?? accentChipBg,
      accentChipFg:
          Color.lerp(accentChipFg, other.accentChipFg, t) ?? accentChipFg,
    );
  }
}
