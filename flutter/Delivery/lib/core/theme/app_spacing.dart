import 'package:flutter/material.dart';

/// Unified AurexSafe Delivery spacing, sizing, and corner radii scale.
abstract final class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;

  static const double inputHeight = 54;
  static const double primaryButtonHeight = 54;
  static const double secondaryButtonHeight = 46;

  static const double fieldRadius = 14;
  static const double buttonRadius = 14;
  static const double cardRadius = 18;
  static const double pillRadius = 999;

  static const EdgeInsets pagePadding = EdgeInsets.all(md);
  static const EdgeInsets cardPadding = EdgeInsets.all(md);
}
