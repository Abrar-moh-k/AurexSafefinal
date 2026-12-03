import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_async_state.dart';
import '../../../models/category_model.dart';
import '../controllers/categories_controller.dart';
import '../widgets/category_icons.dart';
import 'category_sub_screen.dart';

/// Detail screen for a top-level section (الأمن السيبراني / الأمن المادي /
/// السلامة والحماية).
///
/// Loads `GET /customer/categories/{id}` and shows the section's sub-categories,
/// the most-requested products and services, and specialised vendors. Opening a
/// sub-category opens the sub-category detail screen with its product and
/// service cards.
class CategorySectionScreen extends StatefulWidget {
  const CategorySectionScreen({super.key, required this.section});

  final CategoryModel section;

  @override
  State<CategorySectionScreen> createState() => _CategorySectionScreenState();
}

class _CategorySectionScreenState extends State<CategorySectionScreen> {
  late final CategoriesController _controller;
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _controller = CategoriesController();
    _searchController = TextEditingController();
    _searchController.addListener(_onSearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.loadSection(widget.section.id));
  }

  void _onSearchChanged() => setState(() {});

  List<CategoryModel> get _allChildren {
    final raw = _controller.sectionDetail?['children'];
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map((item) => CategoryModel.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }
    return const [];
  }

  List<Map<String, dynamic>> _mapList(String key) {
    final raw = _controller.sectionDetail?[key];
    if (raw is List) {
      return raw.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
    }
    return const [];
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        if (_controller.isLoading && _controller.sectionDetail == null) {
          return Scaffold(
            appBar: AppBar(title: Text(widget.section.name)),
            body: AppLoadingState(message: AppLocalizations.translate('جارٍ تحميل القسم...')),
          );
        }

        if (_controller.status == CategoriesStatus.error) {
          return Scaffold(
            appBar: AppBar(title: Text(widget.section.name)),
            body: AppErrorState(
              message: _controller.errorMessage ?? AppLocalizations.translate('تعذر تحميل القسم.'),
              onRetry: () => _controller.loadSection(widget.section.id),
            ),
          );
        }

        final query = _searchController.text.trim().toLowerCase();
        final allChildren = _allChildren;
        final children = query.isEmpty
            ? allChildren
            : allChildren
                .where((c) {
                  final name = c.name.toLowerCase();
                  final nameEn = (c.nameEn ?? '').toLowerCase();
                  return name.contains(query) || nameEn.contains(query);
                })
                .toList();
        final products = _mapList('featured_products');
        final services = _mapList('featured_services');
        final vendors = _mapList('vendors');

        return Scaffold(
          appBar: AppBar(title: Text(widget.section.name)),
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
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: context.appBrandTint,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(iconForCategory(widget.section.icon), size: 24, color: context.appPrimary),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                widget.section.name,
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: context.appTextPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (widget.section.description != null && widget.section.description!.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            widget.section.description!,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.6,
                              color: context.appTextSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: AppLocalizations.translate('ابحث في التصنيفات الفرعية...'),
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: context.appBorder),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: context.appBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: context.appPrimary, width: 1.6),
                        ),
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Text(
                      AppLocalizations.translate('التصنيفات الفرعية'),
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: context.appTextPrimary),
                    ),
                  ),
                ),
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final child = children[index];
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                        child: _SubCategoryCard(
                          category: child,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => CategorySubScreen(category: child, parentName: widget.section.name),
                            ),
                          ),
                        ),
                      );
                    },
                    childCount: children.length,
                  ),
                ),
                if (products.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: _SectionHeader(title: AppLocalizations.translate('المنتجات الأكثر طلبًا')),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 160,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: products.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final p = products[index];
                          return _ProductCard(
                            name: p['name']?.toString() ?? '',
                            price: p['price']?.toString() ?? '',
                            imageUrl: p['image_url']?.toString(),
                            vendor: p['vendor'] is Map ? (p['vendor'] as Map)['name']?.toString() : null,
                            onTap: () => Navigator.of(context).pushNamed(
                              AppRoutes.productDetails,
                              arguments: {'productId': int.tryParse(p['id']?.toString() ?? '')},
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
                if (services.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: _SectionHeader(title: AppLocalizations.translate('الخدمات المميزة')),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 170,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: services.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final s = services[index];
                          return _ServiceCard(
                            name: s['name']?.toString() ?? '',
                            description: s['description']?.toString(),
                            price: s['price']?.toString() ?? '',
                            priceUnit: s['price_unit']?.toString(),
                            imageUrl: s['image_url']?.toString(),
                            vendor: s['vendor'] is Map ? (s['vendor'] as Map)['name']?.toString() : null,
                            onTap: () => Navigator.of(context).pushNamed(
                              AppRoutes.serviceDetails,
                              arguments: {'serviceId': int.tryParse(s['id']?.toString() ?? '')},
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
                if (vendors.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: _SectionHeader(title: AppLocalizations.translate('الموردون المتخصصون')),
                  ),
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final v = vendors[index];
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                          child: _VendorRow(
                            name: v['name']?.toString() ?? '',
                            rating: v['rating']?.toString(),
                            onTap: () => Navigator.of(context).pushNamed(
                              AppRoutes.vendorStore,
                              arguments: {'vendorId': int.tryParse(v['id']?.toString() ?? '')},
                            ),
                          ),
                        );
                      },
                      childCount: vendors.length,
                    ),
                  ),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        title,
        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: context.appTextPrimary),
      ),
    );
  }
}

class _SubCategoryCard extends StatelessWidget {
  const _SubCategoryCard({required this.category, required this.onTap});
  final CategoryModel category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.appBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: context.appBrandTint,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(iconForCategory(category.icon), size: 22, color: context.appPrimary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        category.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.appTextPrimary),
                      ),
                      if ((category.nameEn ?? '').isNotEmpty)
                        Text(
                          category.nameEn!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: context.appTextSecondary),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${category.totalCount}',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: context.appTextSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.name, required this.price, required this.imageUrl, this.vendor, required this.onTap});
  final String name;
  final String price;
  final String? imageUrl;
  final String? vendor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 150,
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.appBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(color: Colors.transparent, child: InkWell(onTap: onTap, child: _cardBody(context))),
    );
  }

  Widget _cardBody(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          child: AspectRatio(
            aspectRatio: 1.2,
            child: imageUrl != null && imageUrl!.isNotEmpty
                ? Image.network(imageUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _placeholder(context))
                : _placeholder(context),
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
          child: Text(price, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: context.appPrimary)),
        ),
      ],
    );
  }

  Widget _placeholder(BuildContext context) {
    return Container(
      color: context.appSurfaceMuted,
      child: const Icon(Icons.image_outlined, color: Colors.black26),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({
    required this.name,
    required this.description,
    required this.price,
    this.priceUnit,
    this.imageUrl,
    this.vendor,
    required this.onTap,
  });

  final String name;
  final String? description;
  final String price;
  final String? priceUnit;
  final String? imageUrl;
  final String? vendor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 200,
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.appBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(color: Colors.transparent, child: InkWell(onTap: onTap, child: _body(context))),
    );
  }

  Widget _body(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          child: AspectRatio(
            aspectRatio: 1.4,
            child: imageUrl != null && imageUrl!.isNotEmpty
                ? Image.network(imageUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: context.appSurfaceMuted, child: const Icon(Icons.handyman_outlined, color: Colors.black26)))
                : Container(color: context.appSurfaceMuted, child: const Icon(Icons.handyman_outlined, color: Colors.black26)),
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
        ),
        if (description != null && description!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(description!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, color: Colors.black54)),
          ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
          child: Text('$price $priceUnit'.trim(), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: context.appPrimary)),
        ),
      ],
    );
  }
}

class _VendorRow extends StatelessWidget {
  const _VendorRow({required this.name, required this.rating, required this.onTap});
  final String name;
  final String? rating;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.appBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(color: context.appBrandTint, borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.store_rounded, size: 20, color: Colors.black45),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700))),
                if (rating != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star_rounded, size: 14, color: Color(0xFFF0A202)),
                      const SizedBox(width: 3),
                      Text(rating!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
