import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/theme/app_theme.dart';

/// Bottom navigation for the customer app.
///
/// Five destinations as required by the navigation contract:
/// التصنيفات · المفضلة · الرئيسية (البارز) · السلة · حسابي
///
/// The centre destination (الرئيسية) is visually raised above the bar with a
/// circular brand container and a soft shadow, while the remaining destinations
/// sit in a clean white bar. Destinations that need an account are guarded
/// locally (a guest is redirected to login instead of landing on an empty
/// protected screen).
class CustomerBottomNavigation extends StatelessWidget {
  const CustomerBottomNavigation({
    super.key,
    required this.currentIndex,
    this.isGuest = false,
  });

  final int currentIndex;
  final bool isGuest;

  static const _routes = <String>[
    AppRoutes.categories,
    AppRoutes.favorites,
    AppRoutes.home,
    AppRoutes.cart,
    AppRoutes.profile,
  ];

  /// Indices 1..4 require a session (favorites, home-cart, cart, account).
  static const _protectedFrom = 1;

  static const _centerIndex = 2;

  Future<void> _navigate(BuildContext context, int index) async {
    if (index == currentIndex) return;

    if (index >= _protectedFrom) {
      final token = await TokenStorage().readToken();
      final hasActiveToken = token != null && token.trim().isNotEmpty;
      if (!hasActiveToken) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.translate('سجّل الدخول للوصول إلى هذه الميزة.'),
                style: const TextStyle(fontFamily: 'Cairo'),
              ),
            ),
          );
        Navigator.of(context).pushNamed(AppRoutes.login);
        return;
      }
    }

    if (!context.mounted) return;
    Navigator.of(context).pushReplacementNamed(_routes[index]);
  }

  @override
  Widget build(BuildContext context) {
    final selected = currentIndex.clamp(0, _routes.length - 1);
    final primary = context.appPrimary;
    final inactive = context.appTextSecondary;

    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: context.appSurface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            children: [
              for (var i = 0; i < _routes.length; i++)
                Expanded(
                  child: i == _centerIndex
                      ? _CenterDestination(
                          isSelected: selected == i,
                          label: AppLocalizations.translate('الرئيسية'),
                          icon: Icons.home_rounded,
                          primary: primary,
                          onTap: () => _navigate(context, i),
                        )
                      : _Destination(
                          isSelected: selected == i,
                          label: _labelFor(i),
                          icon: _iconFor(i, selected == i),
                          inactive: inactive,
                          primary: primary,
                          onTap: () => _navigate(context, i),
                        ),
                ),
              ],
          ),
        ),
      ),
    );
  }

  String _labelFor(int index) => switch (index) {
        0 => AppLocalizations.translate('التصنيفات'),
        1 => AppLocalizations.translate('المفضلة'),
        3 => AppLocalizations.translate('السلة'),
        _ => AppLocalizations.translate('حسابي'),
      };

  IconData _iconFor(int index, bool selected) => switch (index) {
        0 => selected ? Icons.grid_view_rounded : Icons.grid_view_outlined,
        1 => selected ? Icons.favorite_rounded : Icons.favorite_outline_rounded,
        3 => selected ? Icons.shopping_cart_rounded : Icons.shopping_cart_outlined,
        _ => selected ? Icons.person_rounded : Icons.person_outline_rounded,
      };
}

class _Destination extends StatelessWidget {
  const _Destination({
    required this.isSelected,
    required this.label,
    required this.icon,
    required this.inactive,
    required this.primary,
    required this.onTap,
  });

  final bool isSelected;
  final String label;
  final IconData icon;
  final Color inactive;
  final Color primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? primary : inactive;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CenterDestination extends StatelessWidget {
  const _CenterDestination({
    required this.isSelected,
    required this.label,
    required this.icon,
    required this.primary,
    required this.onTap,
  });

  final bool isSelected;
  final String label;
  final IconData icon;
  final Color primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Transform.translate(
            offset: const Offset(0, -14),
            child: Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: primary,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: primary.withOpacity(0.45),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Icon(icon, color: Colors.white, size: 26),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w700,
              color: primary,
            ),
          ),
        ],
      ),
    );
  }
}
