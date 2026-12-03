import 'package:flutter/material.dart';

import '../../../core/theme/app_responsive.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_async_state.dart';
import '../../../core/widgets/delivery_status_badge.dart';
import '../../../models/delivery_model.dart';
import '../../../services/delivery_service.dart';
import 'delivery_details_screen.dart';
import 'delivery_history_screen.dart';

class AvailableDeliveriesScreen extends StatefulWidget {
  const AvailableDeliveriesScreen({super.key, required this.service});

  final DeliveryService service;

  @override
  State<AvailableDeliveriesScreen> createState() =>
      _AvailableDeliveriesScreenState();
}

class _AvailableDeliveriesScreenState extends State<AvailableDeliveriesScreen> {
  final _searchCtrl = TextEditingController();
  final List<DeliveryModel> _items = [];

  String _tab = 'active';
  String _sort = 'latest';
  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  static const _tabs = <({String key, String label})>[
    (key: 'active', label: 'النشطة'),
    (key: 'new', label: 'جديدة'),
    (key: 'in_progress', label: 'قيد التوصيل'),
    (key: 'completed', label: 'مكتملة'),
    (key: 'failed', label: 'فاشلة'),
  ];

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      setState(() {
        _loading = true;
        _error = null;
        _page = 1;
      });
    } else {
      if (_loadingMore || !_hasMore) return;
      setState(() => _loadingMore = true);
    }

    try {
      final result = await widget.service.deliveriesPage(
        tab: _tab,
        query: _searchCtrl.text.trim(),
        sort: _sort,
        page: reset ? 1 : _page + 1,
        perPage: 15,
      );
      if (!mounted) return;
      setState(() {
        if (reset) _items.clear();
        _items.addAll(result.items);
        _page = result.currentPage;
        _hasMore = result.hasMore;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  Future<void> _quickAccept(DeliveryModel delivery) async {
    try {
      await widget.service.updateStatus(delivery.id, 'accepted');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('تم قبول مهمة الطلب ${delivery.orderNumber}.')),
        );
      }
      await _load(reset: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('مهام التوصيل'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'ترتيب النتائج',
            icon: const Icon(Icons.sort_rounded),
            initialValue: _sort,
            onSelected: (value) {
              setState(() => _sort = value);
              _load(reset: true);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'latest', child: Text('الأحدث أولًا')),
              PopupMenuItem(value: 'fee_desc', child: Text('الأعلى أجرًا')),
              PopupMenuItem(value: 'oldest', child: Text('الأقدم أولًا')),
            ],
          ),
          IconButton(
            tooltip: 'سجل التوصيلات',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                  builder: (_) =>
                      DeliveryHistoryScreen(service: widget.service)),
            ),
            icon: const Icon(Icons.history_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Search & filter bar
            Padding(
              padding: EdgeInsets.fromLTRB(
                AppResponsive.horizontalPadding(context),
                AppSpacing.sm,
                AppResponsive.horizontalPadding(context),
                AppSpacing.xs,
              ),
              child: TextField(
                controller: _searchCtrl,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _load(reset: true),
                decoration: InputDecoration(
                  hintText: 'ابحث برقم الطلب أو اسم العميل أو العنوان...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchCtrl.clear();
                            _load(reset: true);
                          },
                          icon: const Icon(Icons.clear_rounded),
                        )
                      : null,
                ),
              ),
            ),
            SizedBox(
              height: 46,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(
                    horizontal: AppResponsive.horizontalPadding(context)),
                itemCount: _tabs.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(width: AppSpacing.xs),
                itemBuilder: (_, idx) {
                  final t = _tabs[idx];
                  final selected = _tab == t.key;
                  return ChoiceChip(
                    label: Text(t.label),
                    selected: selected,
                    onSelected: (_) {
                      if (_tab == t.key) return;
                      setState(() => _tab = t.key);
                      _load(reset: true);
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Expanded(
              child: _loading
                  ? const AppLoadingState(message: 'جارٍ جلب مهام التوصيل...')
                  : _error != null && _items.isEmpty
                      ? AppErrorState(
                          message: _error!, onRetry: () => _load(reset: true))
                      : _items.isEmpty
                          ? AppEmptyState(
                              icon: Icons.local_shipping_outlined,
                              message:
                                  'لا توجد مهام مطابقة لهذا التصنيف حاليًا.',
                              action: OutlinedButton.icon(
                                onPressed: () => _load(reset: true),
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('تحديث القائمة'),
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: () => _load(reset: true),
                              child: ListView.separated(
                                padding: EdgeInsets.fromLTRB(
                                  AppResponsive.horizontalPadding(context),
                                  AppSpacing.xs,
                                  AppResponsive.horizontalPadding(context),
                                  AppSpacing.xl,
                                ),
                                itemCount: _items.length + (_hasMore ? 1 : 0),
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: AppSpacing.sm),
                                itemBuilder: (_, idx) {
                                  if (idx == _items.length) {
                                    return Center(
                                      child: OutlinedButton(
                                        onPressed: _loadingMore
                                            ? null
                                            : () => _load(reset: false),
                                        child: _loadingMore
                                            ? const SizedBox(
                                                width: 18,
                                                height: 18,
                                                child:
                                                    CircularProgressIndicator(
                                                        strokeWidth: 2),
                                              )
                                            : const Text('تحميل المزيد'),
                                      ),
                                    );
                                  }

                                  final delivery = _items[idx];
                                  return _DeliveryTaskCard(
                                    delivery: delivery,
                                    tokens: tokens,
                                    onTap: () async {
                                      await Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => DeliveryDetailsScreen(
                                            service: widget.service,
                                            deliveryId: delivery.id,
                                          ),
                                        ),
                                      );
                                      if (mounted) _load(reset: true);
                                    },
                                    onQuickAccept: delivery.status == 'assigned'
                                        ? () => _quickAccept(delivery)
                                        : null,
                                  );
                                },
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeliveryTaskCard extends StatelessWidget {
  const _DeliveryTaskCard({
    required this.delivery,
    required this.tokens,
    required this.onTap,
    this.onQuickAccept,
  });

  final DeliveryModel delivery;
  final AppThemeTokens tokens;
  final VoidCallback onTap;
  final VoidCallback? onQuickAccept;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'طلب ${delivery.orderNumber}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  DeliveryStatusBadge(status: delivery.status, compact: true),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xxs,
                children: [
                  _MiniChip(
                    icon: Icons.payments_outlined,
                    label:
                        '${delivery.deliveryFee.toStringAsFixed(2)} ر.س أجر التوصيل',
                    bg: tokens.successSurface,
                    fg: tokens.success,
                  ),
                  _MiniChip(
                    icon: delivery.isCashOnDelivery
                        ? Icons.money_rounded
                        : Icons.credit_card_outlined,
                    label: delivery.isCashOnDelivery
                        ? 'دفع عند الاستلام (COD)'
                        : 'مدفوع مسبقًا',
                    bg: delivery.isCashOnDelivery
                        ? tokens.warningSurface
                        : tokens.infoSurface,
                    fg: delivery.isCashOnDelivery
                        ? tokens.warning
                        : tokens.info,
                  ),
                  if (delivery.distanceKm != null)
                    _MiniChip(
                      icon: Icons.route_outlined,
                      label: '${delivery.distanceKm!.toStringAsFixed(1)} كم',
                      bg: tokens.surfaceSubtle,
                      fg: tokens.mutedText,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              if (delivery.pickupAddress != null) ...[
                _AddressLine(
                  icon: Icons.storefront_outlined,
                  label:
                      'الاستلام: ${delivery.vendorName ?? 'المتجر'} — ${delivery.pickupAddress!}',
                  color: tokens.info,
                ),
                const SizedBox(height: 4),
              ],
              _AddressLine(
                icon: Icons.location_on_outlined,
                label:
                    'التسليم: ${delivery.customerName}${delivery.deliveryAddress != null ? ' — ${delivery.deliveryAddress!}' : ''}',
                color: tokens.success,
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  if (onQuickAccept != null) ...[
                    Expanded(
                      child: ElevatedButton(
                        onPressed: onQuickAccept,
                        child: const Text('قبول المهمة'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                  ],
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onTap,
                      child: const Text('التفاصيل'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({
    required this.icon,
    required this.label,
    required this.bg,
    required this.fg,
  });

  final IconData icon;
  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSpacing.pillRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  color: fg, fontSize: 11.5, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _AddressLine extends StatelessWidget {
  const _AddressLine(
      {required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}
