import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_async_state.dart';
import '../../../models/category_model.dart';
import '../controllers/categories_controller.dart';
import '../widgets/category_icons.dart';

/// Detail screen for a sub-category.
///
/// Loads `GET /customer/categories/{id}` and renders the product cards and
/// service cards that belong to this category, matching the required
/// product/service card layout (image, name, brand/vendor, price, rating,
/// availability, and the add-to-cart / request-service actions).
class CategorySubScreen extends StatefulWidget {
  const CategorySubScreen({super.key, required this.category, required this.parentName});

  final CategoryModel category;
  final String parentName;

  @override
  State<CategorySubScreen> createState() => _CategorySubScreenState();
}

class _CategorySubScreenState extends State<CategorySubScreen> {
  late final CategoriesController _controller;

  @override
  void initState() {
    super.initState();
    _controller = CategoriesController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.loadSection(widget.category.id));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _mapList(String key) {
    final raw = _controller.sectionDetail?[key];
    if (raw is List) {
      return raw.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
    }
    return const [];
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        if (_controller.isLoading && _controller.sectionDetail == null) {
          return Scaffold(
            appBar: AppBar(title: Text(widget.category.name)),
            body: AppLoadingState(message: AppLocalizations.translate('جارٍ تحميل التصنيف...')),
          );
        }

        if (_controller.status == CategoriesStatus.error) {
          return Scaffold(
            appBar: AppBar(title: Text(widget.category.name)),
            body: AppErrorState(
              message: _controller.errorMessage ?? AppLocalizations.translate('تعذر تحميل التصنيف.'),
              onRetry: () => _controller.loadSection(widget.category.id),
            ),
          );
        }

        final products = _mapList('featured_products');
        final services = _mapList('featured_services');

        return Scaffold(
          appBar: AppBar(title: Text(widget.category.name)),
          body: SafeArea(
            top: false,
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: context.appBrandTint,
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(iconForCategory(widget.category.icon), size: 22, color: context.appPrimary),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                widget.category.name,
                                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: context.appTextPrimary),
                              ),
                            ),
                          ],
                        ),
                        if (widget.parentName.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              widget.parentName,
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.appTextSecondary),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Text(
                      AppLocalizations.translate('المنتجات'),
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: context.appTextPrimary),
                    ),
                  ),
                ),
                if (products.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      child: AppEmptyState(
                        icon: Icons.inventory_2_outlined,
                        message: AppLocalizations.translate('لا توجد منتجات في هذا التصنيف.'),
                      ),
                    ),
                  )
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final p = products[index];
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: _ProductCard(
                            id: int.tryParse(p['id']?.toString() ?? '') ?? 0,
                            name: p['name']?.toString() ?? '',
                            brand: p['brand']?.toString(),
                            description: p['description']?.toString(),
                            price: p['price']?.toString() ?? '',
                            compareAtPrice: p['compare_at_price']?.toString(),
                            isPromotion: p['is_promotion_active'] == true,
                            imageUrl: p['image_url']?.toString(),
                            vendor: p['vendor'] is Map ? (p['vendor'] as Map)['name']?.toString() : null,
                            vendorId: p['vendor'] is Map ? int.tryParse((p['vendor'] as Map)['id']?.toString() ?? '') : null,
                            city: p['city']?.toString(),
                            inStock: p['in_stock'] != false,
                            rating: p['rating']?.toDouble(),
                            reviewsCount: int.tryParse(p['reviews_count']?.toString() ?? '') ?? 0,
                            onTap: () => Navigator.of(context).pushNamed(
                              AppRoutes.productDetails,
                              arguments: {'productId': int.tryParse(p['id']?.toString() ?? '')},
                            ),
                          ),
                        );
                      },
                      childCount: products.length,
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Text(
                      AppLocalizations.translate('الخدمات'),
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: context.appTextPrimary),
                    ),
                  ),
                ),
                if (services.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      child: AppEmptyState(
                        icon: Icons.handyman_outlined,
                        message: AppLocalizations.translate('لا توجد خدمات في هذا التصنيف.'),
                      ),
                    ),
                  )
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final s = services[index];
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: _ServiceCard(
                            id: int.tryParse(s['id']?.toString() ?? '') ?? 0,
                            name: s['name']?.toString() ?? '',
                            description: s['description']?.toString(),
                            price: s['price']?.toString() ?? '',
                            priceUnit: s['price_unit']?.toString(),
                            imageUrl: s['image_url']?.toString(),
                            provider: s['vendor'] is Map ? (s['vendor'] as Map)['name']?.toString() : null,
                            providerId: s['vendor'] is Map ? int.tryParse((s['vendor'] as Map)['id']?.toString() ?? '') : null,
                            coverage: _coverage(s),
                            rating: s['rating']?.toDouble(),
                            reviewsCount: int.tryParse(s['reviews_count']?.toString() ?? '') ?? 0,
                            onTap: () => Navigator.of(context).pushNamed(
                              AppRoutes.serviceDetails,
                              arguments: {'serviceId': int.tryParse(s['id']?.toString() ?? '')},
                            ),
                          ),
                        );
                      },
                      childCount: services.length,
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
          ),
        );
      },
    );
  }

  String _coverage(Map<String, dynamic> service) {
    String? coverageRaw = null;
    final raw = service['coverage_areas'];
    if (raw is List && raw.isNotEmpty) {
      final areas = raw.take(3).map((e) => e?.toString()).whereType<String>().toList();
      if (areas.isNotEmpty) coverageRaw = areas.join('، ');
    }
    return coverageRaw ?? '';
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.id,
    required this.name,
    required this.price,
    this.brand,
    this.description,
    this.compareAtPrice,
    this.isPromotion = false,
    this.imageUrl,
    this.vendor,
    this.vendorId,
    this.city,
    this.inStock = true,
    this.rating,
    required this.reviewsCount,
    required this.onTap,
  });

  final int id;
  final String name;
  final String price;
  final String? brand;
  final String? description;
  final String? compareAtPrice;
  final bool isPromotion;
  final String? imageUrl;
  final String? vendor;
  final int? vendorId;
  final String? city;
  final bool inStock;
  final double? rating;
  final int reviewsCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.appBorder),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 12, offset: const Offset(0, 3)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            child: SizedBox(
              height: 150,
              width: double.infinity,
              child: imageUrl != null && imageUrl!.isNotEmpty
                  ? Image.network(imageUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _placeholder(context))
                  : _placeholder(context),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (isPromotion)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(color: context.appPrimary, borderRadius: BorderRadius.circular(10)),
                        child: Text(
                          AppLocalizations.translate('عرض'),
                          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                if (brand != null && brand!.isNotEmpty)
                  Text(
                    AppLocalizations.translate('العلامة التجارية') + ': $brand',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: context.appTextSecondary),
                  ),
                const SizedBox(height: 4),
                if (description != null && description!.isNotEmpty)
                  Flexible(
                    child: Text(
                      description!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: context.appTextSecondary),
                    ),
                  ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        price,
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: context.appPrimary),
                      ),
                    ),
                    if (compareAtPrice != null && compareAtPrice!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(
                          compareAtPrice!,
                          style: TextStyle(fontSize: 12, color: context.appTextSecondary, decoration: TextDecoration.lineThrough),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.store_rounded, size: 13, color: context.appTextSecondary),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        vendor ?? AppLocalizations.translate('غير محدد'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: context.appTextSecondary),
                      ),
                    ),
                    if (vendorId != null)
                      IconButton(
                        onPressed: () => Navigator.of(context).pushNamed(
                          AppRoutes.vendorStore,
                          arguments: {'vendorId': vendorId},
                        ),
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        tooltip: AppLocalizations.translate('عرض متجر المورد'),
                        icon: const Icon(Icons.arrow_outward_rounded, size: 14, color: Colors.black45),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    if (city != null && city!.isNotEmpty) ...[
                      Icon(Icons.location_on_rounded, size: 13, color: context.appTextSecondary),
                      const SizedBox(width: 4),
                      Text(city!, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: context.appTextSecondary)),
                      const SizedBox(width: 12),
                    ],
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: inStock ? const Color(0xFFE8F5EC) : const Color(0xFFFDECEC),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        inStock ? AppLocalizations.translate('متوفر') : AppLocalizations.translate('غير متوفر'),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: inStock ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    if (rating != null)
                      Icon(Icons.star_rounded, size: 13, color: const Color(0xFFF0A202)),
                    if (rating != null)
                      Text(
                        rating!.toStringAsFixed(1),
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                    if (reviewsCount > 0)
                      Text(
                        '(${reviewsCount})',
                        style: const TextStyle(fontSize: 11, color: Colors.black45),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(context).pushNamed(
                        AppRoutes.productDetails,
                        arguments: {'productId': id},
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      backgroundColor: context.appPrimary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                    label: Text(AppLocalizations.translate('أضف إلى السلة')),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _placeholder(BuildContext context) {
    return Container(color: context.appSurfaceMuted, child: const Icon(Icons.image_outlined, color: Colors.black26));
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({
    required this.id,
    required this.name,
    required this.price,
    required this.onTap,
    this.description,
    this.priceUnit,
    this.imageUrl,
    this.provider,
    this.providerId,
    this.coverage,
    this.rating,
    required this.reviewsCount,
  });

  final int id;
  final String name;
  final String price;
  final VoidCallback onTap;
  final String? description;
  final String? priceUnit;
  final String? imageUrl;
  final String? provider;
  final int? providerId;
  final String? coverage;
  final double? rating;
  final int reviewsCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.appBorder),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 12, offset: const Offset(0, 3)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            child: SizedBox(
              height: 150,
              width: double.infinity,
              child: imageUrl != null && imageUrl!.isNotEmpty
                  ? Image.network(imageUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _placeholder(context))
                  : _placeholder(context),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (description != null && description!.isNotEmpty)
                  Flexible(
                    child: Text(
                      description!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: context.appTextSecondary),
                    ),
                  ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      price,
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: context.appPrimary),
                    ),
                    if (priceUnit != null && priceUnit!.isNotEmpty)
                      Text(
                        priceUnit!,
                        style: TextStyle(fontSize: 12, color: context.appTextSecondary),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.store_rounded, size: 13, color: context.appTextSecondary),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        provider ?? AppLocalizations.translate('غير محدد'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: context.appTextSecondary),
                      ),
                    ),
                    if (providerId != null)
                      IconButton(
                        onPressed: () => Navigator.of(context).pushNamed(
                          AppRoutes.vendorStore,
                          arguments: {'vendorId': providerId},
                        ),
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        tooltip: AppLocalizations.translate('عرض متجر المورد'),
                        icon: const Icon(Icons.arrow_outward_rounded, size: 14, color: Colors.black45),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    if (coverage != null && coverage!.isNotEmpty) ...[
                      Icon(Icons.map_outlined, size: 13, color: context.appTextSecondary),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          coverage!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: context.appTextSecondary),
                        ),
                      ),
                    ],
                    if (rating != null)
                      Icon(Icons.star_rounded, size: 13, color: const Color(0xFFF0A202)),
                    if (rating != null)
                      Text(rating!.toStringAsFixed(1), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                    if (reviewsCount > 0)
                      Text('(${reviewsCount})', style: const TextStyle(fontSize: 11, color: Colors.black45)),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(context).pushNamed(
                        AppRoutes.serviceDetails,
                        arguments: {'serviceId': id},
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      backgroundColor: context.appPrimary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.handyman_rounded, size: 18),
                    label: Text(AppLocalizations.translate('اطلب هذه الخدمة')),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _placeholder(BuildContext context) {
    return Container(color: context.appSurfaceMuted, child: const Icon(Icons.handyman_outlined, color: Colors.black26));
  }
}
