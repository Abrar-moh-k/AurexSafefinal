import 'package:flutter/material.dart';

import '../theme/app_typography.dart';

/// A clean, raised-centre bottom navigation bar shared across the AurexSafe apps.
///
/// White bar, muted inactive icons, brand-coloured active icon, and a circular
/// centre destination lifted above the bar with a soft shadow. Labels sit under
/// each icon. The centre index is configurable so each app can place its most
/// important operational destination there.
///
/// Colours come from the active theme's `ColorScheme` so each app keeps its own
/// AurexSafe brand identity.
class AurexBottomNavigationBar extends StatelessWidget {
  const AurexBottomNavigationBar({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    this.centerIndex = 2,
  });

  /// Each destination: (label, inactive icon, active icon).
  final List<({String label, IconData icon, IconData activeIcon})> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final int centerIndex;

  @override
  Widget build(BuildContext context) {
    final selected = selectedIndex.clamp(0, destinations.length - 1);
    final scheme = Theme.of(context).colorScheme;
    final primary = scheme.primary;
    final inactive = scheme.onSurfaceVariant;

    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: scheme.surface,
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
              for (var i = 0; i < destinations.length; i++)
                Expanded(
                  child: i == centerIndex
                      ? _CenterDestination(
                          isSelected: selected == i,
                          label: destinations[i].label,
                          icon: destinations[i].activeIcon,
                          primary: primary,
                          onTap: () => onSelected(i),
                        )
                      : _Destination(
                          isSelected: selected == i,
                          label: destinations[i].label,
                          icon: selected == i ? destinations[i].activeIcon : destinations[i].icon,
                          inactive: inactive,
                          primary: primary,
                          onTap: () => onSelected(i),
                        ),
                ),
            ],
          ),
        ),
      ),
    );
  }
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
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppTypography.fontFamily,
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppTypography.fontFamily,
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
