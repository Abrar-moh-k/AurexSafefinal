import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_async_state.dart';
import '../../../models/category_model.dart';
import '../../home/widgets/customer_bottom_navigation.dart';
import '../controllers/categories_controller.dart';
import '../widgets/category_icons.dart';
import 'category_section_screen.dart';

/// Category browser (bottom-navigation tab).
///
/// Shows the three top-level AurexSafe sections returned by
/// `GET /customer/categories`; opening a section loads its sub-categories,
/// featured products/services and specialised vendors on the section screen.
/// The search box filters sections server-side (debounced in the controller).
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key, this.controller});

  final CategoriesController? controller;

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  late final CategoriesController _controller;
  late final bool _ownsController;
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? CategoriesController();
    _ownsController = widget.controller == null;
    _searchController = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load());
  }

  @override
  void dispose() {
    _searchController.dispose();
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: Text(AppLocalizations.translate('التصنيفات')),
          actions: [
            IconButton(
              tooltip: AppLocalizations.translate('البحث'),
              onPressed: () => Navigator.of(context).pushNamed(AppRoutes.search),
              icon: const Icon(Icons.search_rounded),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              _SearchField(controller: _searchController, onChanged: _controller.search),
              Expanded(child: _buildContent(context)),
            ],
          ),
        ),
        bottomNavigationBar: const CustomerBottomNavigation(currentIndex: 0),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    if (_controller.isLoading && _controller.categories.isEmpty) {
      return AppLoadingState(message: AppLocalizations.translate('جارٍ تحميل التصنيفات...'));
    }

    if (_controller.status == CategoriesStatus.error && _controller.categories.isEmpty) {
      return AppErrorState(
        message: _controller.errorMessage ?? AppLocalizations.translate('تعذر تحميل التصنيفات.'),
        onRetry: () => _controller.load(refresh: true),
      );
    }

    if (_controller.categories.isEmpty) {
      final searching = _searchController.text.trim().isNotEmpty;
      return AppEmptyState(
        icon: Icons.category_outlined,
        message: searching
            ? AppLocalizations.translate('لا توجد تصنيفات مطابقة لبحثك.')
            : AppLocalizations.translate('لا توجد تصنيفات متاحة حاليًا.'),
        action: searching
            ? OutlinedButton(
                onPressed: () {
                  _searchController.clear();
                  _controller.load(refresh: true);
                },
                child: Text(AppLocalizations.translate('مسح البحث')),
              )
            : null,
      );
    }

    return RefreshIndicator(
      color: context.appPrimary,
      onRefresh: () => _controller.load(refresh: true),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        itemCount: _controller.categories.length,
        separatorBuilder: (_, __) => const SizedBox(height: 14),
        itemBuilder: (context, index) {
          final section = _controller.categories[index];
          return _SectionCard(
            section: section,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => CategorySectionScreen(section: section),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: AppLocalizations.translate('ابحث في التصنيفات...'),
          prefixIcon: const Icon(Icons.search_rounded, size: 20),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              if (value.text.isEmpty) return const SizedBox.shrink();
              return IconButton(
                tooltip: AppLocalizations.translate('مسح البحث'),
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
                icon: const Icon(Icons.close_rounded, size: 18),
              );
            },
          ),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.section, required this.onTap});

  final CategoryModel section;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.appBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: context.appBrandTint,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(iconForCategory(section.icon), size: 28, color: context.appPrimary),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        section.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: context.appTextPrimary,
                        ),
                      ),
                      if (section.description != null && section.description!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Flexible(
                          child: Text(
                            section.description!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: context.appTextSecondary,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _CountChip(
                            icon: Icons.inventory_2_outlined,
                            count: section.productCount,
                            label: AppLocalizations.translate('منتجات'),
                          ),
                          const SizedBox(width: 8),
                          _CountChip(
                            icon: Icons.handyman_outlined,
                            count: section.serviceCount,
                            label: AppLocalizations.translate('خدمات'),
                          ),
                          const SizedBox(width: 8),
                          _CountChip(
                            icon: Icons.arrow_forward_rounded,
                            count: section.children.length,
                            label: AppLocalizations.translate('تصنيفات فرعية'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip({required this.icon, required this.count, required this.label});

  final IconData icon;
  final int count;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: context.appSurfaceMuted,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: context.appTextSecondary),
          const SizedBox(width: 3),
          Text(
            '$count $label',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: context.appTextSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
