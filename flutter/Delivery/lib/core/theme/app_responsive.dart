import 'package:flutter/material.dart';

import 'app_spacing.dart';

/// Responsive breakpoint helper ensuring zero RenderFlex overflow across
/// 320px, 360px, 375px, 390px, 412px, 430px phones and tablets.
abstract final class AppResponsive {
  static double width(BuildContext context) => MediaQuery.sizeOf(context).width;

  static bool isCompact(BuildContext context) => width(context) <= 360;

  static bool isMedium(BuildContext context) =>
      width(context) > 360 && width(context) <= 480;

  static bool isTablet(BuildContext context) => width(context) >= 600;

  static double horizontalPadding(BuildContext context) {
    final w = width(context);
    if (w <= 340) return AppSpacing.sm;
    if (w >= 720) return AppSpacing.xl;
    return AppSpacing.md;
  }

  static int gridColumns(BuildContext context,
      {int compact = 2, int tablet = 4}) {
    final w = width(context);
    if (w < 340) return 1;
    if (w >= 720) return tablet;
    if (w >= 540) return 3;
    return compact;
  }

  static double maxContentWidth(BuildContext context) =>
      isTablet(context) ? 840 : double.infinity;
}

/// Centers content on wide tablets while keeping edge-to-edge fluidity on phones.
class ResponsiveContent extends StatelessWidget {
  const ResponsiveContent({
    super.key,
    required this.child,
    this.padding,
    this.maxWidth = 840,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final hPad = AppResponsive.horizontalPadding(context);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: padding ??
              EdgeInsets.symmetric(horizontal: hPad, vertical: AppSpacing.md),
          child: child,
        ),
      ),
    );
  }
}
