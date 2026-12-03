import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_async_state.dart';
import '../../../models/category_model.dart';
import '../../../models/marketplace_item.dart';
import '../controllers/home_controller.dart';
import '../widgets/catalog_card.dart';
import '../widgets/customer_bottom_navigation.dart';

/// Customer home / discovery screen.
///
/// Everything below is theme-driven (light + dark), Arabic-first, and laid out
/// with `LayoutBuilder` + width caps so it behaves from a 320dp phone up to a
/// tablet in landscape. Section order follows commercial priority: identity and
/// search → welcome → categories → featured products/services → popular.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.controller});

  final HomeController? controller;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late final HomeController _controller;
  late final bool _ownsController;

  final GlobalKey _categoriesKey = GlobalKey();
  final GlobalKey _featuredProductsKey = GlobalKey();
  final GlobalKey _featuredServicesKey = GlobalKey();
  final GlobalKey _popularProductsKey = GlobalKey();
  final GlobalKey _popularServicesKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = widget.controller ?? HomeController();
    _ownsController = widget.controller == null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load(refresh: true));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      _controller.load(refresh: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  void _scrollToSection(GlobalKey key) {
    final targetContext = key.currentContext;
    if (targetContext == null) return;
    Scrollable.ensureVisible(
      targetContext,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
      alignment: 0.04,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => Scaffold(
        body: SafeArea(child: _buildBody(context)),
        bottomNavigationBar: CustomerBottomNavigation(
          currentIndex: 2,
          isGuest: _controller.data?.profile.role == 'guest',
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_controller.status == HomeStatus.loading && _controller.data == null) {
      return AppLoadingState(message: AppLocalizations.translate('جارٍ تحميل الصفحة الرئيسية...'));
    }

    if (_controller.status == HomeStatus.error && _controller.data == null) {
      return AppErrorState(
        message: _controller.errorMessage ?? AppLocalizations.translate('تعذر تحميل المحتوى. تحقق من الاتصال.'),
        onRetry: () => _controller.load(refresh: true),
      );
    }

    final data = _controller.data;
    if (data == null || _controller.isEmpty) {
      return AppEmptyState(
        message: AppLocalizations.translate('لا يوجد محتوى معروض حاليًا.'),
        icon: Icons.inventory_2_outlined,
        action: OutlinedButton(
          onPressed: () => _controller.load(refresh: true),
          child: Text(AppLocalizations.translate('تحديث')),
        ),
      );
    }

    final isGuest = data.profile.role == 'guest';
    final stripHeight = _stripHeight(context);

    return RefreshIndicator(
      color: context.appPrimary,
      onRefresh: () => _controller.load(refresh: true),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final horizontal = constraints.maxWidth < 400 ? 14.0 : (constraints.maxWidth < 600 ? 16.0 : 24.0);
          final cardWidth = constraints.maxWidth >= 900 ? 216.0 : (constraints.maxWidth < 360 ? 164.0 : 190.0);

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.symmetric(horizontal: horizontal),
                    sliver: SliverToBoxAdapter(
                      child: _TopBar(
                        notifications: data.unreadNotificationsCount,
                        chats: data.unreadChatsCount,
                        isGuest: isGuest,
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.symmetric(horizontal: horizontal),
                    sliver: SliverToBoxAdapter(
                      child: _WelcomeSection(
                        name: data.profile.name,
                        isGuest: isGuest,
                        onProfileTap: () => Navigator.of(context).pushNamed(isGuest ? AppRoutes.login : AppRoutes.profile),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.symmetric(horizontal: horizontal),
                    sliver: SliverToBoxAdapter(
                      child: _SearchField(onTap: () => Navigator.of(context).pushNamed(AppRoutes.search)),
                    ),
                  ),
                  SliverToBoxAdapter(child: _QuickSectionNavigation(
                    onCategoriesTap: () => _scrollToSection(_categoriesKey),
                    onProductsTap: () => _scrollToSection(_featuredProductsKey),
                    onServicesTap: () => _scrollToSection(_featuredServicesKey),
                    onPopularTap: () => _scrollToSection(_popularProductsKey),
                  )),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(horizontal, 4, horizontal, 8),
                    sliver: SliverToBoxAdapter(
                      child: _BrandBanner(
                        onBrowse: () => Navigator.of(context).pushNamed(AppRoutes.categories),
                      ),
                    ),
                  ),
                  if (data.categories.isNotEmpty) ...[
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: horizontal),
                      sliver: SliverToBoxAdapter(
                        child: _SectionHeader(
                          key: _categoriesKey,
                          title: AppLocalizations.translate('تصفح التصنيفات'),
                          onSeeAll: () => Navigator.of(context).pushNamed(AppRoutes.categories),
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: _CategoryStrip(
                        categories: data.categories,
                        onTap: (category) => Navigator.of(context).pushNamed(
                          AppRoutes.search,
                          arguments: {'categoryId': category.id, 'categoryName': category.name},
                        ),
                      ),
                    ),
                  ],
                  if (data.featuredProducts.isNotEmpty) ...[
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: horizontal),
                      sliver: SliverToBoxAdapter(
                        child: _SectionHeader(
                          key: _featuredProductsKey,
                          title: AppLocalizations.translate('منتجات مميزة'),
                          onSeeAll: () => Navigator.of(context).pushNamed(AppRoutes.search, arguments: {'type': 'product'}),
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: _CatalogStrip(
                        items: data.featuredProducts,
                        height: stripHeight,
                        cardWidth: cardWidth,
                        onTap: (item) => Navigator.of(context).pushNamed(AppRoutes.productDetails, arguments: item),
                      ),
                    ),
                  ],
                  if (data.featuredServices.isNotEmpty) ...[
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: horizontal),
                      sliver: SliverToBoxAdapter(
                        child: _SectionHeader(
                          key: _featuredServicesKey,
                          title: AppLocalizations.translate('خدمات مميزة'),
                          onSeeAll: () => Navigator.of(context).pushNamed(AppRoutes.search, arguments: {'type': 'service'}),
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: _CatalogStrip(
                        items: data.featuredServices,
                        height: stripHeight,
                        cardWidth: cardWidth,
                        onTap: (item) => Navigator.of(context).pushNamed(AppRoutes.serviceDetails, arguments: item),
                      ),
                    ),
                  ],
                  if (data.popularProducts.isNotEmpty) ...[
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: horizontal),
                      sliver: SliverToBoxAdapter(
                        child: _SectionHeader(
                          key: _popularProductsKey,
                          title: AppLocalizations.translate('الأكثر طلبًا'),
                          onSeeAll: () => Navigator.of(context).pushNamed(
                            AppRoutes.search,
                            arguments: {'type': 'product', 'sort': 'rating'},
                          ),
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: _CatalogStrip(
                        items: data.popularProducts,
                        height: stripHeight,
                        cardWidth: cardWidth,
                        onTap: (item) => Navigator.of(context).pushNamed(AppRoutes.productDetails, arguments: item),
                      ),
                    ),
                  ],
                  if (data.popularServices.isNotEmpty) ...[
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: horizontal),
                      sliver: SliverToBoxAdapter(
                        child: _SectionHeader(
                          key: _popularServicesKey,
                          title: AppLocalizations.translate('خدمات الأكثر طلبًا'),
                          onSeeAll: () => Navigator.of(context).pushNamed(
                            AppRoutes.search,
                            arguments: {'type': 'service', 'sort': 'rating'},
                          ),
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: _CatalogStrip(
                        items: data.popularServices,
                        height: stripHeight,
                        cardWidth: cardWidth,
                        onTap: (item) => Navigator.of(context).pushNamed(AppRoutes.serviceDetails, arguments: item),
                      ),
                    ),
                  ],
                  const SliverToBoxAdapter(child: SizedBox(height: 28)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Height of a horizontal card strip, enlarged when the user picks a bigger
  /// font so the clamped text never overflows its card.
  double _stripHeight(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return 252 + (scale.clamp(0.9, 1.4) - 1) * 130;
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.notifications, required this.chats, required this.isGuest});

  final int notifications;
  final int chats;
  final bool isGuest;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      child: Row(
        children: [
          Image.asset(
            AppConstants.logoAsset,
            width: 34,
            height: 34,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => Icon(Icons.shield_outlined, color: context.appPrimary, size: 32),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: TextStyle(fontFamily: 'Cairo', fontSize: 19, fontWeight: FontWeight.w800),
                children: [
                  TextSpan(text: 'Aurex', style: TextStyle(color: context.appTextPrimary)),
                  TextSpan(text: 'Safe', style: TextStyle(color: context.appPrimary)),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          _BadgeIconButton(
            icon: Icons.notifications_none_rounded,
            count: notifications,
            tooltip: AppLocalizations.translate('الإشعارات'),
            onTap: () => Navigator.of(context).pushNamed(AppRoutes.notifications),
          ),
          _BadgeIconButton(
            icon: Icons.chat_bubble_outline_rounded,
            count: chats,
            tooltip: AppLocalizations.translate('المحادثات'),
            onTap: () => Navigator.of(context).pushNamed(AppRoutes.chat),
          ),
          const SizedBox(width: 2),
          InkWell(
            onTap: () => Navigator.of(context).pushNamed(isGuest ? AppRoutes.login : AppRoutes.profile),
            borderRadius: BorderRadius.circular(24),
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: context.appSurfaceMuted,
                shape: BoxShape.circle,
                border: Border.all(color: context.appBorder),
              ),
              child: Icon(
                isGuest ? Icons.login_rounded : Icons.person_rounded,
                size: 20,
                color: context.appPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BadgeIconButton extends StatelessWidget {
  const _BadgeIconButton({
    required this.icon,
    required this.count,
    required this.onTap,
    required this.tooltip,
  });

  final IconData icon;
  final int count;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) => IconButton(
        onPressed: onTap,
        tooltip: tooltip,
        icon: Badge(
          isLabelVisible: count > 0,
          label: Text(count > 99 ? '99+' : '$count'),
          child: Icon(icon, size: 22),
        ),
      );
}

class _WelcomeSection extends StatelessWidget {
  const _WelcomeSection({
    required this.name,
    required this.isGuest,
    required this.onProfileTap,
  });

  final String name;
  final bool isGuest;
  final VoidCallback onProfileTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isGuest
                      ? AppLocalizations.translate('مرحبًا بك في AurexSafe')
                      : '${AppLocalizations.translate('مرحبًا')} $name',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  isGuest
                      ? AppLocalizations.translate('تصفح المنتجات والخدمات بحرية، وسجّل الدخول عند الطلب.')
                      : AppLocalizations.translate('اكتشف معدات وأنظمة السلامة والأمن وخدمات الفحص والتركيب.'),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 12, height: 1.55),
                ),
              ],
            ),
          ),
          if (isGuest) ...[
            const SizedBox(width: 10),
            OutlinedButton(
              onPressed: onProfileTap,
              style: OutlinedButton.styleFrom(minimumSize: const Size(72, 42), padding: const EdgeInsets.symmetric(horizontal: 14)),
              child: Text(
                AppLocalizations.translate('دخول'),
                style: const TextStyle(fontFamily: 'Cairo', fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: AppLocalizations.translate('البحث'),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: context.appSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.appBorder),
            ),
            child: Row(
              children: [
                Icon(Icons.search_rounded, color: context.appTextSecondary, size: 21),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    AppLocalizations.translate('ابحث عن منتج، خدمة، أو متجر...'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'Cairo', fontSize: 12.5, color: context.appTextSecondary),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _QuickSectionNavigation extends StatelessWidget {
  const _QuickSectionNavigation({
    required this.onCategoriesTap,
    required this.onProductsTap,
    required this.onServicesTap,
    required this.onPopularTap,
  });

  final VoidCallback onCategoriesTap;
  final VoidCallback onProductsTap;
  final VoidCallback onServicesTap;
  final VoidCallback onPopularTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 48,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            _QuickChip(icon: Icons.grid_view_rounded, label: AppLocalizations.translate('التصنيفات'), onTap: onCategoriesTap),
            _QuickChip(icon: Icons.inventory_2_outlined, label: AppLocalizations.translate('منتجات مميزة'), onTap: onProductsTap),
            _QuickChip(icon: Icons.handyman_outlined, label: AppLocalizations.translate('خدمات مميزة'), onTap: onServicesTap),
            _QuickChip(icon: Icons.local_fire_department_outlined, label: AppLocalizations.translate('الأكثر طلبًا'), onTap: onPopularTap),
          ],
        ),
      );
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: ActionChip(
          onPressed: onTap,
          avatar: Icon(icon, size: 15, color: context.appPrimary),
          label: Text(
            label,
            style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5, fontWeight: FontWeight.w600, color: context.appTextPrimary),
          ),
          backgroundColor: context.appSurface,
          side: BorderSide(color: context.appBorder),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      );
}

/// Brand banner. Deliberately contains no invented discount, percentage, or
/// expiry date: those must come from real promotion data before they are shown.
class _BrandBanner extends StatelessWidget {
  const _BrandBanner({required this.onBrowse});

  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    final primary = context.appPrimary;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.centerStart,
          end: AlignmentDirectional.centerEnd,
          colors: [primary, Color.lerp(primary, Colors.white, 0.22) ?? primary],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 7,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  AppLocalizations.translate('معدات وأنظمة السلامة والأمن'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 16,
                    height: 1.3,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  AppLocalizations.translate(
                    'منتجات معتمدة وخدمات فحص وتركيب وصيانة من مقدمي خدمة موثوقين.',
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11,
                    height: 1.5,
                    color: Colors.white.withOpacity(0.95),
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: onBrowse,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: primary,
                    minimumSize: const Size(96, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                  child: Text(AppLocalizations.translate('تصفح التصنيفات')),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Icon(
              Icons.shield_rounded,
              size: 72,
              color: Colors.white.withOpacity(0.9),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({super.key, required this.title, required this.onSeeAll});

  final String title;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: context.appTextPrimary,
                ),
              ),
            ),
            TextButton(
              onPressed: onSeeAll,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(48, 40),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    AppLocalizations.translate('عرض الكل'),
                    style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5, fontWeight: FontWeight.w700, color: context.appPrimary),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Directionality.of(context) == TextDirection.rtl
                        ? Icons.chevron_left_rounded
                        : Icons.chevron_right_rounded,
                    size: 16,
                    color: context.appPrimary,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _CategoryStrip extends StatelessWidget {
  const _CategoryStrip({required this.categories, required this.onTap});

  final List<CategoryModel> categories;
  final ValueChanged<CategoryModel> onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 112,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          scrollDirection: Axis.horizontal,
          itemCount: categories.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (context, index) {
            final category = categories[index];
            return InkWell(
              onTap: () => onTap(category),
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                width: 84,
                child: Column(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: context.appBrandTint,
                        shape: BoxShape.circle,
                        border: Border.all(color: context.appPrimary.withOpacity(0.18)),
                      ),
                      child: Icon(_categoryIcon(category.icon), color: context.appPrimary, size: 24),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      category.name,
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: context.appTextPrimary,
                      ),
                    ),
                    if (category.totalCount > 0)
                      Text(
                        '${category.totalCount}',
                        maxLines: 1,
                        style: TextStyle(fontFamily: 'Cairo', fontSize: 9.5, color: context.appTextSecondary),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      );

  static IconData _categoryIcon(String value) => switch (value) {
        'fire_extinguisher' => Icons.local_fire_department,
        'health_and_safety' => Icons.health_and_safety,
        'videocam' => Icons.videocam,
        'door_front' => Icons.meeting_room,
        'notifications_active' => Icons.notifications_active,
        'security' => Icons.security,
        'medical_services' => Icons.medical_services,
        'traffic' => Icons.traffic,
        _ => Icons.category_outlined,
      };
}

class _CatalogStrip extends StatelessWidget {
  const _CatalogStrip({
    required this.items,
    required this.onTap,
    required this.height,
    required this.cardWidth,
  });

  final List<MarketplaceItem> items;
  final ValueChanged<MarketplaceItem> onTap;
  final double height;
  final double cardWidth;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          scrollDirection: Axis.horizontal,
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (context, index) => CatalogCard(
            item: items[index],
            width: cardWidth,
            onTap: () => onTap(items[index]),
          ),
        ),
      );
}
