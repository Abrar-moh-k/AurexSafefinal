import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_async_state.dart';
import '../../home/widgets/customer_bottom_navigation.dart';
import '../controllers/favorite_controller.dart';
import '../models/favorite_model.dart';

/// Saved products and services.
///
/// Layout: responsive list (1 column) that becomes a 2-column grid on wide
/// screens; the list is rebuilt from [FavoriteController] so removals are
/// reflected immediately. All colours come from the central theme tokens so
/// dark mode works without per-screen overrides.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key, this.controller});

  final FavoriteController? controller;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  late final FavoriteController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? FavoriteController();
    _ownsController = widget.controller == null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load());
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: Text(AppLocalizations.translate('المفضلة')),
        ),
        body: Column(
          children: [
            _TypeSelector(controller: _controller),
            Expanded(child: _body(context)),
          ],
        ),
        bottomNavigationBar: const CustomerBottomNavigation(currentIndex: 1),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_controller.isLoading && _controller.favorites.isEmpty) {
      return AppLoadingState(message: AppLocalizations.translate('جارٍ تحميل المفضلة...'));
    }

    if (_controller.status == FavoriteStatus.error && _controller.favorites.isEmpty) {
      return AppErrorState(
        message: _controller.errorMessage ?? AppLocalizations.translate('تعذر تحميل المفضلة.'),
        onRetry: _controller.load,
      );
    }

    final items = _controller.visibleFavorites;
    if (items.isEmpty) {
      return AppEmptyState(
        message: _controller.selectedType == 'service'
            ? AppLocalizations.translate('لا توجد خدمات محفوظة في المفضلة')
            : AppLocalizations.translate('لا توجد منتجات محفوظة في المفضلة'),
        icon: Icons.favorite_border_rounded,
      );
    }

    return RefreshIndicator(
      color: context.appPrimary,
      onRefresh: _controller.load,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final horizontal = constraints.maxWidth >= 600 ? 24.0 : 16.0;
          final columns = constraints.maxWidth >= 1000
              ? 3
              : constraints.maxWidth >= 600
                  ? 2
                  : 1;
          return ListView(
            padding: EdgeInsets.fromLTRB(horizontal, 8, horizontal, 24),
            children: [
              if (columns == 1)
                ...items.map(
                  (item) => _FavoriteCard(
                    item: item,
                    onOpen: () => _open(item),
                    onRemove: () => _remove(item),
                  ),
                )
              else
                _ResponsiveGrid(
                  columns: columns,
                  children: items
                      .map(
                        (item) => _FavoriteCard(
                          item: item,
                          onOpen: () => _open(item),
                          onRemove: () => _remove(item),
                        ),
                      )
                      .toList(growable: false),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _remove(FavoriteModel item) async {
    final removed = await _controller.remove(item);
    if (!mounted) return;
    if (!removed) {
      _snack(
        _controller.errorMessage ?? AppLocalizations.translate('تعذر حذف العنصر من المفضلة.'),
        isError: true,
      );
      return;
    }
    _snack(AppLocalizations.translate('تم حذف العنصر من المفضلة'));
  }

  void _open(FavoriteModel item) => Navigator.of(context).pushNamed(
        item.isProduct ? AppRoutes.productDetails : AppRoutes.serviceDetails,
        arguments: item.itemId,
      );

  void _snack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
        ),
      );
  }
}

class _TypeSelector extends StatelessWidget {
  const _TypeSelector({required this.controller});

  final FavoriteController controller;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: SegmentedButton<String>(
        segments: [
          ButtonSegment(
            value: 'product',
            label: Text(AppLocalizations.translate('المنتجات')),
            icon: const Icon(Icons.shopping_bag_outlined),
          ),
          ButtonSegment(
            value: 'service',
            label: Text(AppLocalizations.translate('الخدمات')),
            icon: const Icon(Icons.handyman_outlined),
          ),
        ],
        selected: {controller.selectedType},
        onSelectionChanged: (value) => controller.selectType(value.first),
        style: ButtonStyle(
          padding: WidgetStateProperty.all(const EdgeInsets.symmetric(vertical: 10, horizontal: 12)),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? context.appPrimary : context.appSurface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? Colors.white : context.appTextSecondary,
          ),
          iconColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? Colors.white : context.appPrimary,
          ),
          side: WidgetStateProperty.all(BorderSide(color: context.appBorder)),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ),
    );
  }
}

class _ResponsiveGrid extends StatelessWidget {
  const _ResponsiveGrid({required this.columns, required this.children});

  final int columns;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: columns,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 0,
      crossAxisSpacing: 12,
      childAspectRatio: 3.1,
      children: children,
    );
  }
}

class _FavoriteCard extends StatelessWidget {
  const _FavoriteCard({required this.item, required this.onOpen, required this.onRemove});

  final FavoriteModel item;
  final VoidCallback onOpen;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final price = '${item.price.toStringAsFixed(2)} ${_currencyLabel(item)}';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.appBorder),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(width: 72, height: 72, child: _Image(item: item)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: context.appTextPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        price,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: context.appPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.star_rounded, size: 16, color: AppTheme.warning),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              '${item.rating.toStringAsFixed(1)} (${item.reviewsCount})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: context.appTextSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: onRemove,
                  tooltip: AppLocalizations.translate('حذف من المفضلة'),
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.favorite_rounded, color: context.appDanger),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Image extends StatelessWidget {
  const _Image({required this.item});

  final FavoriteModel item;

  @override
  Widget build(BuildContext context) {
    final url = item.imageUrl;
    if (url == null || url.isEmpty) {
      return Container(
        color: context.appSurfaceMuted,
        child: Icon(Icons.image_outlined, color: context.appPrimary),
      );
    }
    return Image.network(
      url,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        color: context.appSurfaceMuted,
        child: Icon(Icons.broken_image_outlined, color: context.appTextSecondary),
      ),
    );
  }
}

String _currencyLabel(FavoriteModel item) => item.isProduct ? 'ر.س' : 'للساعة';
