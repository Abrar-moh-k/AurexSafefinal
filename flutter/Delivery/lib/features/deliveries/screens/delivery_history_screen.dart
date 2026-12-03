import 'package:flutter/material.dart';

import '../../../core/theme/app_responsive.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_async_state.dart';
import '../../../core/widgets/delivery_status_badge.dart';
import '../../../models/delivery_model.dart';
import '../../../services/delivery_service.dart';
import 'delivery_details_screen.dart';

class DeliveryHistoryScreen extends StatefulWidget {
  const DeliveryHistoryScreen({super.key, required this.service});

  final DeliveryService service;

  @override
  State<DeliveryHistoryScreen> createState() => _DeliveryHistoryScreenState();
}

class _DeliveryHistoryScreenState extends State<DeliveryHistoryScreen> {
  final _searchCtrl = TextEditingController();
  final List<DeliveryModel> _items = [];
  String _filter = 'completed';
  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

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
        tab: _filter == 'all' ? null : _filter,
        status: _filter == 'cancelled' ? 'cancelled' : null,
        query: _searchCtrl.text.trim(),
        page: reset ? 1 : _page + 1,
        perPage: 20,
      );
      if (!mounted) return;
      setState(() {
        if (reset) _items.clear();
        _items.addAll(
          _filter == 'all'
              ? result.items.where((d) => d.isCompleted)
              : result.items,
        );
        _page = result.currentPage;
        _hasMore = result.hasMore;
      });
    } catch (e) {
      if (mounted)
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('سجل التوصيلات')),
      body: SafeArea(
        child: Column(
          children: [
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
                decoration: const InputDecoration(
                  hintText: 'ابحث في السجل برقم الطلب أو العميل...',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
            ),
            SizedBox(
              height: 46,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(
                    horizontal: AppResponsive.horizontalPadding(context)),
                children: [
                  ChoiceChip(
                    label: const Text('المكتملة'),
                    selected: _filter == 'completed',
                    onSelected: (_) {
                      setState(() => _filter = 'completed');
                      _load(reset: true);
                    },
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  ChoiceChip(
                    label: const Text('الفاشلة'),
                    selected: _filter == 'failed',
                    onSelected: (_) {
                      setState(() => _filter = 'failed');
                      _load(reset: true);
                    },
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  ChoiceChip(
                    label: const Text('الكل (المنتهية)'),
                    selected: _filter == 'all',
                    onSelected: (_) {
                      setState(() => _filter = 'all');
                      _load(reset: true);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Expanded(
              child: _loading
                  ? const AppLoadingState(
                      message: 'جارٍ تحميل سجل التوصيلات...')
                  : _error != null && _items.isEmpty
                      ? AppErrorState(
                          message: _error!, onRetry: () => _load(reset: true))
                      : _items.isEmpty
                          ? const AppEmptyState(
                              icon: Icons.history_toggle_off_rounded,
                              message:
                                  'لا توجد توصيلات مكتملة أو منتهية في السجل بعد.',
                            )
                          : RefreshIndicator(
                              onRefresh: () => _load(reset: true),
                              child: ListView.separated(
                                padding: EdgeInsets.all(
                                    AppResponsive.horizontalPadding(context)),
                                itemCount: _items.length + (_hasMore ? 1 : 0),
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: AppSpacing.xs),
                                itemBuilder: (_, idx) {
                                  if (idx == _items.length) {
                                    return Center(
                                      child: OutlinedButton(
                                        onPressed: _loadingMore
                                            ? null
                                            : () => _load(reset: false),
                                        child: const Text('تحميل المزيد'),
                                      ),
                                    );
                                  }
                                  final item = _items[idx];
                                  return Card(
                                    child: ListTile(
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 14, vertical: 8),
                                      title: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              'طلب ${item.orderNumber}',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleSmall,
                                            ),
                                          ),
                                          DeliveryStatusBadge(
                                              status: item.status,
                                              compact: true),
                                        ],
                                      ),
                                      subtitle: Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                                '${item.customerName} • ${item.deliveryAddress ?? '—'}'),
                                            const SizedBox(height: 4),
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Text(
                                                  'الأجر: ${item.deliveryFee.toStringAsFixed(2)} ر.س',
                                                  style: TextStyle(
                                                      color: tokens.success,
                                                      fontWeight:
                                                          FontWeight.w700),
                                                ),
                                                if (item.deliveredAt != null)
                                                  Text(
                                                    item.deliveredAt!.substring(
                                                        0,
                                                        item.deliveredAt!
                                                                    .length >=
                                                                10
                                                            ? 10
                                                            : item.deliveredAt!
                                                                .length),
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .labelSmall,
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      trailing: const Icon(
                                          Icons.chevron_left_rounded),
                                      onTap: () => Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => DeliveryDetailsScreen(
                                            service: widget.service,
                                            deliveryId: item.id,
                                          ),
                                        ),
                                      ),
                                    ),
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
