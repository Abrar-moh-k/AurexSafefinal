import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/marketplace_item.dart';

/// Product / service card used across home, search, and category strips.
///
/// All colours come from the theme (so dark mode is correct), the layout is
/// width-parameterised (compact phones vs tablets), and long text is clamped
/// with ellipsis so a large system font cannot overflow the card.
class CatalogCard extends StatelessWidget {
  const CatalogCard({
    super.key,
    required this.item,
    required this.onTap,
    this.width = 190,
  });

  final MarketplaceItem item;
  final VoidCallback onTap;
  final double width;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasDiscount = item.compareAtPrice != null && item.price != null && item.compareAtPrice! > item.price!;
    final priceLabel = _priceLabel(item);

    return SizedBox(
      width: width,
      child: Material(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          mouseCursor: SystemMouseCursors.click,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.appBorder),
            ),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: SizedBox(
                      height: 112,
                      width: double.infinity,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Container(color: context.appSurfaceMuted),
                          if (item.imageUrl == null)
                            _ImageFallback(isService: item.isService)
                          else
                            Image.network(
                              item.imageUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => _ImageFallback(isService: item.isService),
                              loadingBuilder: (context, child, progress) =>
                                  progress == null ? child : Container(color: context.appSurfaceMuted),
                            ),
                          if (hasDiscount)
                            PositionedDirectional(
                              top: 6,
                              start: 6,
                              child: _Badge(
                                text: '-${_discountPercent(item)}%',
                                background: context.appDanger,
                                foreground: Colors.white,
                              ),
                            )
                          else if (item.isBestSeller)
                            PositionedDirectional(
                              top: 6,
                              start: 6,
                              child: _Badge(
                                text: AppLocalizations.translate('الأكثر طلبًا'),
                                background: context.appPrimary,
                                foreground: Colors.white,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontSize: 13,
                      height: 1.35,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.vendorName ?? AppLocalizations.translate('متجر معتمد'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 10.5),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.star_rounded, size: 14, color: AppTheme.warning),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          item.rating == null
                              ? AppLocalizations.translate('جديد')
                              : '${item.rating!.toStringAsFixed(1)} (${item.reviewsCount})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(fontSize: 10.5),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Text(
                          priceLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: context.appPrimary,
                          ),
                        ),
                      ),
                      if (hasDiscount)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(start: 4),
                          child: Text(
                            _formatPrice(item.compareAtPrice!, item.currency),
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 10,
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _priceLabel(MarketplaceItem item) {
    final price = item.price;
    if (price == null) return AppLocalizations.translate('السعر عند الطلب');
    final formatted = _formatPrice(price, item.currency);
    if (!item.isService) return formatted;
    return '${AppLocalizations.translate('يبدأ من')} $formatted';
  }

  static String _formatPrice(double value, String currency) {
    final rounded = value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toStringAsFixed(2);
    return '$rounded $currency';
  }

  static int _discountPercent(MarketplaceItem item) {
    final price = item.price;
    final compare = item.compareAtPrice;
    if (price == null || compare == null || compare <= 0) return 0;
    return (((compare - price) / compare) * 100).round();
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text, required this.background, required this.foreground});

  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            color: foreground,
          ),
        ),
      );
}

class _ImageFallback extends StatelessWidget {
  const _ImageFallback({required this.isService});

  final bool isService;

  @override
  Widget build(BuildContext context) => Center(
        child: Icon(
          isService ? Icons.handyman_outlined : Icons.shield_outlined,
          size: 34,
          color: context.appTextSecondary.withOpacity(0.6),
        ),
      );
}
