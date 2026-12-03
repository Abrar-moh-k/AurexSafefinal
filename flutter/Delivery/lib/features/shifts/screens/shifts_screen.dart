import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../models/delivery_ops_models.dart';
import '../../../services/delivery_service.dart';

/// shift booking + running shift control + worked-hours history.
class DeliveryShiftsScreen extends StatefulWidget {
  const DeliveryShiftsScreen({super.key, required this.service});

  final DeliveryService service;

  @override
  State<DeliveryShiftsScreen> createState() => _DeliveryShiftsScreenState();
}

class _DeliveryShiftsScreenState extends State<DeliveryShiftsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  List<DeliveryShiftModel> _shifts = <DeliveryShiftModel>[];
  DeliveryShiftHistory? _history;
  bool _loading = true;
  String? _error;
  int? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait(<Future<dynamic>>[
        widget.service.shifts(),
        widget.service.shiftHistory(),
      ]);
      if (!mounted) return;
      setState(() {
        _shifts = results[0] as List<DeliveryShiftModel>;
        _history = results[1] as DeliveryShiftHistory;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _act(
      int id, Future<void> Function() action, String successMessage) async {
    setState(() => _busyId = id);
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(successMessage)));
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _confirmCancel(DeliveryShiftModel shift) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إلغاء حجز المناوبة'),
        content: const Text(
            'هل تريد إلغاء حجز هذه المناوبة؟ ستصبح متاحة لمندوب آخر.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('تراجع')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('تأكيد الإلغاء')),
        ],
      ),
    );
    if (confirmed == true) {
      await _act(shift.id, () => widget.service.cancelShiftBooking(shift.id),
          'تم إلغاء الحجز.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'المناوبات',
      refresh: _load,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_history != null) _WorkedHoursCard(history: _history!),
          const SizedBox(height: AppTheme.s12),
          TabBar(
            controller: _tabs,
            labelColor: AppPalette.textPrimary(context),
            indicatorColor: AppPalette.primary(context),
            tabs: const [Tab(text: 'المتاحة'), Tab(text: 'مناوباتي')],
          ),
          const SizedBox(height: AppTheme.s12),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? AppErrorState(message: _error!, onRetry: _load)
                    : TabBarView(
                        controller: _tabs,
                        children: [
                          _buildList(
                              _shifts
                                  .where((s) =>
                                      s.isAvailable || s.status == 'available')
                                  .toList(),
                              available: true),
                          _buildList(_shifts.where((s) => s.isMine).toList(),
                              available: false),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(List<DeliveryShiftModel> shifts,
      {required bool available}) {
    if (shifts.isEmpty) {
      return AppEmptyState(
        icon: Icons.event_available_outlined,
        title: available ? 'لا توجد مناوبات متاحة' : 'لا توجد مناوبات محجوزة',
        message: available
            ? 'تُنشر المناوبات من الإدارة حسب المناطق. تحقق لاحقًا.'
            : 'احجز مناوبة من تبويب «المتاحة» لتبدأ استقبال المهام.',
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: shifts.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppTheme.s8),
      itemBuilder: (context, index) {
        final shift = shifts[index];
        final busy = _busyId == shift.id;
        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      shift.zone?.isNotEmpty == true
                          ? 'منطقة ${shift.zone}'
                          : 'مناوبة توصيل',
                      style: AppTheme.cardTitle
                          .copyWith(color: AppPalette.textPrimary(context)),
                    ),
                  ),
                  StatusPill(
                      label: shift.statusLabel,
                      status: shift.status == 'available'
                          ? 'pending'
                          : shift.status),
                ],
              ),
              const SizedBox(height: AppTheme.s8),
              Row(
                children: [
                  Icon(Icons.schedule_rounded,
                      size: 15, color: AppPalette.textMuted(context)),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      '${_formatDateTime(shift.startAt)} — ${_formatTime(shift.endAt)}',
                      style: AppTheme.secondary
                          .copyWith(color: AppPalette.textMuted(context)),
                    ),
                  ),
                ],
              ),
              if (shift.durationHours != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    'المدة: ${shift.durationHours!.toStringAsFixed(1)} ساعة',
                    style: AppTheme.caption
                        .copyWith(color: AppPalette.textMuted(context)),
                  ),
                ),
              const SizedBox(height: AppTheme.s12),
              if (shift.isAvailable)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: busy
                        ? null
                        : () => _act(
                            shift.id,
                            () => widget.service.bookShift(shift.id),
                            'تم حجز المناوبة.'),
                    icon: busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.check_circle_outline_rounded,
                            size: 18),
                    label: const Text('حجز المناوبة'),
                  ),
                )
              else if (shift.isBooked)
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: busy
                            ? null
                            : () => _act(
                                shift.id,
                                () => widget.service.startShift(shift.id),
                                'بدأت المناوبة.'),
                        icon: const Icon(Icons.play_arrow_rounded, size: 18),
                        label: const Text('بدء المناوبة'),
                      ),
                    ),
                    const SizedBox(width: AppTheme.s8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: busy ? null : () => _confirmCancel(shift),
                        child: const Text('إلغاء الحجز'),
                      ),
                    ),
                  ],
                )
              else if (shift.isRunning)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.danger,
                        foregroundColor: Colors.white),
                    onPressed: busy
                        ? null
                        : () => _act(
                            shift.id,
                            () => widget.service.endShift(shift.id),
                            'انتهت المناوبة.'),
                    icon: const Icon(Icons.stop_circle_outlined, size: 18),
                    label: const Text('إنهاء المناوبة'),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  static String _formatDateTime(DateTime? date) {
    if (date == null) return '—';
    final local = date.toLocal();
    return '${local.day}/${local.month} ${_formatTime(local)}';
  }

  static String _formatTime(DateTime? date) {
    if (date == null) return '—';
    final local = date.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final suffix = local.hour < 12 ? 'ص' : 'م';
    return '$hour:${local.minute.toString().padLeft(2, '0')} $suffix';
  }
}

class _WorkedHoursCard extends StatelessWidget {
  const _WorkedHoursCard({required this.history});

  final DeliveryShiftHistory history;

  @override
  Widget build(BuildContext context) {
    final completed =
        history.items.where((s) => s.status == 'completed').length;
    return AppCard(
      color: AppPalette.surfaceAlt(context),
      borderColor: AppPalette.surfaceAlt(context),
      child: Row(
        children: [
          Expanded(
              child: _stat(
                  context,
                  '${history.workedHours.toStringAsFixed(1)} س',
                  'ساعات العمل')),
          Container(width: 1, height: 34, color: AppPalette.border(context)),
          Expanded(child: _stat(context, '$completed', 'مناوبات مكتملة')),
        ],
      ),
    );
  }

  Widget _stat(BuildContext context, String value, String label) {
    return Column(
      children: [
        Text(value,
            style: AppTheme.sectionTitle
                .copyWith(color: AppPalette.textPrimary(context))),
        const SizedBox(height: 2),
        Text(label,
            style: AppTheme.caption
                .copyWith(color: AppPalette.textMuted(context))),
      ],
    );
  }
}
