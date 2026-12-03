import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import '../theme/app_theme.dart';

class DeliveryStatusBadge extends StatelessWidget {
  const DeliveryStatusBadge(
      {super.key, required this.status, this.compact = false});

  final String status;
  final bool compact;

  static String labelFor(String status) => switch (status) {
        'assigned' => 'مسندة جديدة',
        'accepted' => 'مقبولة',
        'picking_up' => 'في طريق الاستلام',
        'picked_up' => 'تم الاستلام',
        'out_for_delivery' => 'في طريق التسليم',
        'arrived' => 'وصل للموقع',
        'delivered' => 'تم التسليم',
        'failed' => 'تعذر التسليم',
        'cancelled' => 'ملغاة',
        _ => status,
      };

  static IconData iconFor(String status) => switch (status) {
        'assigned' => Icons.assignment_outlined,
        'accepted' => Icons.thumb_up_alt_outlined,
        'picking_up' => Icons.storefront_outlined,
        'picked_up' => Icons.inventory_2_outlined,
        'out_for_delivery' => Icons.local_shipping_outlined,
        'arrived' => Icons.location_on_outlined,
        'delivered' => Icons.verified_outlined,
        'failed' => Icons.error_outline_rounded,
        'cancelled' => Icons.cancel_outlined,
        _ => Icons.info_outline,
      };

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final (Color bg, Color fg) = switch (status) {
      'delivered' => (tokens.successSurface, tokens.success),
      'failed' || 'cancelled' => (tokens.dangerSurface, tokens.danger),
      'arrived' || 'out_for_delivery' => (
          tokens.warningSurface,
          tokens.warning
        ),
      'accepted' || 'picking_up' || 'picked_up' => (
          tokens.infoSurface,
          tokens.info
        ),
      _ => (tokens.accentChipBg, tokens.accentChipFg),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSpacing.pillRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(iconFor(status), size: compact ? 13 : 14, color: fg),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              labelFor(status),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: compact ? 11 : 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
