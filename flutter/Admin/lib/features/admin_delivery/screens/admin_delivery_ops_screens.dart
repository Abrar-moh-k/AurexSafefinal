import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'document_save_stub.dart'
    if (dart.library.io) 'document_save_io.dart'
    if (dart.library.html) 'document_save_web.dart' as document_save;
import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/app_async_state.dart';
import '../models/admin_delivery_ops_models.dart';
import '../services/admin_delivery_ops_service.dart';

/// Delivery operations console: shifts, document review, safety reports,
/// support inbox, payout approvals and reward campaigns in one place.
///
/// The shell (tabs, permission filtering, refresh) is local; every list and
/// mutation goes through [AdminDeliveryOpsService], so the console shows exactly
/// what the backend owns. A 403 renders as "no permission" instead of a generic
/// network error, because a Delivery Manager and a Finance admin legitimately
/// see different tabs.
class DeliveryOpsScreen extends StatefulWidget {
  const DeliveryOpsScreen({super.key, this.service, this.initialTab = 0});

  final AdminDeliveryOpsService? service;
  final int initialTab;

  @override
  State<DeliveryOpsScreen> createState() => _DeliveryOpsScreenState();
}

class _DeliveryOpsScreenState extends State<DeliveryOpsScreen> with SingleTickerProviderStateMixin {
  late final AdminDeliveryOpsService service = widget.service ?? AdminDeliveryOpsService();
  late final TabController _tabs = TabController(length: _tabLabels.length, vsync: this, initialIndex: widget.initialTab);

  static const _tabLabels = <String>['المناوبات', 'الوثائق', 'الأمان', 'الدعم', 'التحويلات', 'المكافآت'];

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(AppColors.background),
        appBar: AppBar(
          title: const Text('مركز عمليات التوصيل'),
          bottom: TabBar(
            controller: _tabs,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [for (final label in _tabLabels) Tab(text: label)],
          ),
        ),
        body: TabBarView(
          controller: _tabs,
          children: [
            _ShiftsTab(service: service),
            _DocumentsTab(service: service),
            _SafetyTab(service: service),
            _SupportTab(service: service),
            _PayoutsTab(service: service),
            _RewardsTab(service: service),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------- shell

/// Common load / error / refresh scaffold for one ops tab.
class _OpsPanel<T> extends StatefulWidget {
  const _OpsPanel({required this.loader, required this.builder, this.filters = const <Widget>[], this.emptyMessage});

  final Future<T> Function() loader;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;
  final List<Widget> filters;
  final String? emptyMessage;

  @override
  State<_OpsPanel<T>> createState() => _OpsPanelState<T>();
}

class _OpsPanelState<T> extends State<_OpsPanel<T>> {
  T? _data;
  Object? _error;
  bool _loading = true;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = _data == null;
        _refreshing = _data != null;
      });
    }
    try {
      final data = await widget.loader();
      if (!mounted) return;
      setState(() {
        _data = data;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reload() => _load();

  @override
  Widget build(BuildContext context) {
    if (_loading && _data == null) return const AppLoadingState();
    if (_data == null) {
      final permission = isPermissionError(_error ?? '');
      return AppErrorState(
        message: permission
            ? 'لا تملك صلاحية الوصول لهذا القسم. تواصل مع مدير النظام لمنحك الصلاحية المناسبة.'
            : (_error?.toString() ?? 'تعذر تحميل البيانات.'),
        onRetry: permission ? null : _reload,
      );
    }
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),
        children: [
          if (_error != null)
            _InlineError(message: _error.toString(), onRetry: _reload)
          else if (_refreshing)
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          if (widget.filters.isNotEmpty) ...[
            Wrap(spacing: 10, runSpacing: 10, children: widget.filters),
            const SizedBox(height: 14),
          ],
          widget.builder(context, _data as T, _reload),
        ],
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Card(
        color: const Color(AppColors.error).withOpacity(.06),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            const Icon(Icons.error_outline, color: Color(AppColors.error)),
            const SizedBox(width: 10),
            Expanded(child: Text(message, maxLines: 3, overflow: TextOverflow.ellipsis)),
            TextButton(onPressed: onRetry, child: const Text('إعادة المحاولة')),
          ]),
        ),
      );
}

class _OpsHeader extends StatelessWidget {
  const _OpsHeader({required this.title, required this.subtitle, required this.icon, this.action});

  final String title;
  final String subtitle;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: const Color(AppColors.brandBurgundy).withOpacity(.12),
              child: Icon(icon, color: const Color(AppColors.brandBurgundy)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800, color: Color(AppColors.darkBlue))),
                const SizedBox(height: 3),
                Text(subtitle, style: const TextStyle(color: Color(AppColors.textSecondary), fontSize: 12.5)),
              ]),
            ),
            if (action != null) action!,
          ]),
        ),
      );
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: color.withOpacity(.12), borderRadius: BorderRadius.circular(20)),
        child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800)),
      );
}

class _Empty extends StatelessWidget {
  const _Empty(this.message);
  final String message;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Center(
              child: Text(message,
                  textAlign: TextAlign.center, style: const TextStyle(color: Color(AppColors.textSecondary)))),
        ),
      );
}

String _dateTime(DateTime? value) {
  if (value == null) return '—';
  final local = value.toLocal();
  return '${local.year}/${local.month.toString().padLeft(2, '0')}/${local.day.toString().padLeft(2, '0')} '
      '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

String _money(double value) => '${value.toStringAsFixed(2)} ر.س';

Future<String?> _promptText(BuildContext context, String title, {String hint = '', bool required = true}) async {
  final controller = TextEditingController();
  final result = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        maxLines: 4,
        autofocus: true,
        decoration: InputDecoration(hintText: hint),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
        FilledButton(
          onPressed: () {
            final text = controller.text.trim();
            if (required && text.isEmpty) return;
            Navigator.pop(context, text);
          },
          child: const Text('تأكيد'),
        ),
      ],
    ),
  );
  controller.dispose();
  return result;
}

void _toast(BuildContext context, String message, {bool error = false}) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(message),
    backgroundColor: error ? const Color(AppColors.error) : null,
  ));
}

// --------------------------------------------------------------------- shifts
class _ShiftsTab extends StatefulWidget {
  const _ShiftsTab({required this.service});
  final AdminDeliveryOpsService service;

  @override
  State<_ShiftsTab> createState() => _ShiftsTabState();
}

class _ShiftsTabState extends State<_ShiftsTab> {
  String _status = '';

  @override
  Widget build(BuildContext context) => _OpsPanel<List<AdminShiftModel>>(
        loader: () => widget.service.shifts(status: _status),
        filters: [
          for (final option in const <(String, String)>[
            ('', 'الكل'),
            ('available', 'متاحة'),
            ('booked', 'محجوزة'),
            ('in_progress', 'قيد التنفيذ'),
            ('completed', 'مكتملة'),
            ('missed', 'فائتة'),
          ])
            ChoiceChip(
              label: Text(option.$2),
              selected: _status == option.$1,
              onSelected: (_) => setState(() => _status = option.$1),
            ),
        ],
        builder: (context, shifts, reload) {
          final live = shifts.where((shift) => shift.status == 'in_progress').length;
          final open = shifts.where((shift) => shift.status == 'available').length;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _OpsHeader(
              title: 'جدول المناوبات',
              subtitle: '$live مناوبة جارية • $open متاحة للإسناد',
              icon: Icons.event_available_outlined,
              action: FilledButton.icon(
                onPressed: () => _createShift(context, reload),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('مناوبة جديدة'),
              ),
            ),
            const SizedBox(height: 14),
            if (shifts.isEmpty)
              const _Empty('لا توجد مناوبات في هذا الفلتر.')
            else
              ...shifts.map((shift) => Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: (shift.isLive
                                ? const Color(AppColors.success)
                                : const Color(AppColors.brandBurgundy))
                            .withOpacity(.12),
                        child: Icon(Icons.schedule,
                            color: shift.isLive
                                ? const Color(AppColors.success)
                                : const Color(AppColors.brandBurgundy)),
                      ),
                      title: Text(
                        '${shift.zone ?? 'بدون منطقة'} • ${_dateTime(shift.startAt)}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${shift.driverName ?? 'غير محجوزة'}'
                        '${shift.durationHours != null ? ' • ${shift.durationHours!.toStringAsFixed(1)} ساعة' : ''}',
                      ),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        _Chip(
                          label: shift.statusLabel ?? shift.status,
                          color: shift.isLive ? const Color(AppColors.success) : const Color(AppColors.warmGold),
                        ),
                        IconButton(
                          tooltip: shift.isLive ? 'لا يمكن حذف مناوبة جارية' : 'حذف',
                          onPressed: shift.isLive ? null : () => _deleteShift(context, shift, reload),
                          icon: const Icon(Icons.delete_outline, color: Color(AppColors.error)),
                        ),
                      ]),
                    ),
                  )),
          ]);
        },
      );

  Future<void> _createShift(BuildContext context, Future<void> Function() reload) async {
    final start = await showDatePicker(
      context: context,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 120)),
      initialDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (start == null || !context.mounted) return;
    final time = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 8, minute: 0));
    if (time == null || !context.mounted) return;
    final hours = await _promptText(context, 'مدة المناوبة بالساعات', hint: 'مثال: 6');
    if (hours == null || !context.mounted) return;
    final duration = double.tryParse(hours) ?? 0;
    if (duration <= 0 || duration > 12) {
      _toast(context, 'المدة يجب أن تكون بين 1 و12 ساعة.', error: true);
      return;
    }
    final zone = await _promptText(context, 'منطقة المناوبة', hint: 'مثال: شمال الرياض', required: false);
    if (!context.mounted) return;

    final startAt = DateTime(start.year, start.month, start.day, time.hour, time.minute);
    try {
      final created = await widget.service.createShifts(
        startAt: startAt,
        endAt: startAt.add(Duration(minutes: (duration * 60).round())),
        zone: zone ?? '',
      );
      if (!context.mounted) return;
      _toast(context, 'تم إنشاء ${created.length} مناوبة.');
      await reload();
    } catch (error) {
      if (context.mounted) _toast(context, error.toString(), error: true);
    }
  }

  Future<void> _deleteShift(BuildContext context, AdminShiftModel shift, Future<void> Function() reload) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف المناوبة'),
        content: Text('سيتم حذف مناوبة ${_dateTime(shift.startAt)}. لا يمكن التراجع.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('حذف')),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await widget.service.deleteShift(shift.id);
      if (!context.mounted) return;
      _toast(context, 'تم حذف المناوبة.');
      await reload();
    } catch (error) {
      if (context.mounted) _toast(context, error.toString(), error: true);
    }
  }
}

// ------------------------------------------------------------------ documents
class _DocumentsTab extends StatefulWidget {
  const _DocumentsTab({required this.service});
  final AdminDeliveryOpsService service;

  @override
  State<_DocumentsTab> createState() => _DocumentsTabState();
}

class _DocumentsTabState extends State<_DocumentsTab> {
  String _status = 'pending';

  @override
  Widget build(BuildContext context) => _OpsPanel<OpsPage<AdminDocumentModel>>(
        loader: () => widget.service.documents(reviewStatus: _status),
        filters: [
          for (final option in const <(String, String)>[
            ('pending', 'قيد المراجعة'),
            ('approved', 'معتمدة'),
            ('rejected', 'مرفوضة'),
            ('', 'الكل'),
          ])
            ChoiceChip(
              label: Text(option.$2),
              selected: _status == option.$1,
              onSelected: (_) => setState(() => _status = option.$1),
            ),
        ],
        builder: (context, page, reload) {
          final pending = (page.meta['pending'] as num?)?.toInt() ?? 0;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _OpsHeader(
              title: 'مراجعة وثائق المندوبين',
              subtitle: '$pending وثيقة بانتظار قرارك • ${page.total} ضمن هذا الفلتر',
              icon: Icons.verified_user_outlined,
            ),
            const SizedBox(height: 14),
            if (page.items.isEmpty)
              const _Empty('لا توجد وثائق في هذا الفلتر.')
            else
              ...page.items.map((document) => Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(
                                '${document.documentTypeLabel ?? document.documentType} • ${document.driverName ?? 'مندوب'}',
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${document.driverPhone ?? 'بدون رقم'} • أُرسلت ${_dateTime(document.createdAt)}',
                                style: const TextStyle(color: Color(AppColors.textSecondary), fontSize: 12.5),
                              ),
                            ]),
                          ),
                          _Chip(
                            label: document.reviewStatusLabel ?? document.reviewStatus,
                            color: switch (document.reviewStatus) {
                              'approved' => const Color(AppColors.success),
                              'rejected' => const Color(AppColors.error),
                              _ => const Color(AppColors.warmGold),
                            },
                          ),
                        ]),
                        const SizedBox(height: 8),
                        Wrap(spacing: 8, runSpacing: 6, children: [
                          if (document.number != null && document.number!.isNotEmpty)
                            _Chip(label: 'رقم: ${document.number}', color: const Color(AppColors.textSecondary)),
                          if (document.expiresAt != null)
                            _Chip(label: 'تنتهي ${_dateTime(document.expiresAt)}', color: const Color(AppColors.textSecondary)),
                          if (document.isExpired) const _Chip(label: 'منتهية', color: Color(AppColors.error)),
                          if (document.expiresSoon && !document.isExpired)
                            const _Chip(label: 'تنتهي قريبًا', color: Color(AppColors.warmGold)),
                        ]),
                        if (document.rejectionReason != null && document.rejectionReason!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text('سبب الرفض: ${document.rejectionReason}',
                              style: const TextStyle(color: Color(AppColors.error), fontSize: 12.5)),
                        ],
                        const SizedBox(height: 10),
                        Row(children: [
                          if (document.fileUrl != null)
                            TextButton.icon(
                              onPressed: () => _showFile(context, document),
                              icon: const Icon(Icons.open_in_new, size: 18),
                              label: const Text('عرض الملف'),
                            ),
                          const Spacer(),
                          if (document.isPending) ...[
                            OutlinedButton(
                              onPressed: () => _reject(context, document, reload),
                              style: OutlinedButton.styleFrom(foregroundColor: const Color(AppColors.error)),
                              child: const Text('رفض'),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: () => _approve(context, document, reload),
                              child: const Text('اعتماد'),
                            ),
                          ],
                        ]),
                      ]),
                    ),
                  )),
          ]);
        },
      );

  void _showFile(BuildContext context, AdminDocumentModel document) {
    final request = widget.service.documentBytes(document.id);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(document.documentTypeLabel ?? 'الملف'),
        content: SizedBox(
          width: 520,
          child: FutureBuilder<Uint8List>(
            future: request,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const SizedBox(height: 90, child: Center(child: CircularProgressIndicator()));
              }
              if (snapshot.hasError || !snapshot.hasData) {
                return const Text('تعذر تحميل الوثيقة؛ تحقق من الصلاحية واتصال الخادم.');
              }
              final bytes = snapshot.data!;
              final isPdf = bytes.length >= 4 && bytes[0] == 0x25 && bytes[1] == 0x50 && bytes[2] == 0x44 && bytes[3] == 0x46;
              final isJpeg = bytes.length >= 2 && bytes[0] == 0xff && bytes[1] == 0xd8;
              final isPng = bytes.length >= 4 && bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4e && bytes[3] == 0x47;
              final isWebp = bytes.length >= 12 && bytes[0] == 0x52 && bytes[1] == 0x49 && bytes[2] == 0x46 && bytes[3] == 0x46 && bytes[8] == 0x57 && bytes[9] == 0x45 && bytes[10] == 0x42 && bytes[11] == 0x50;
              final extension = isPdf ? 'pdf' : isJpeg ? 'jpg' : isPng ? 'png' : isWebp ? 'webp' : 'bin';
              final mime = isPdf ? 'application/pdf' : isJpeg ? 'image/jpeg' : isPng ? 'image/png' : isWebp ? 'image/webp' : 'application/octet-stream';
              return SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (isPdf)
                    const Text('ملف PDF محمي؛ نزّل نسخة لفتحها في عارض آمن.')
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 420),
                      child: Image.memory(bytes, fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Text('لا تتوفر معاينة لهذا الملف.')),
                    ),
                  const SizedBox(height: 12),
                  const Text('الوثيقة حساسة؛ احفظها فقط على جهاز مصرح وآمن.', textAlign: TextAlign.center),
                  TextButton.icon(
                    icon: const Icon(Icons.download_outlined),
                    label: const Text('حفظ نسخة'),
                    onPressed: () async {
                      try {
                        final saved = await document_save.saveProtectedDocument(bytes, 'delivery-document-${document.id}.$extension', mime);
                        if (!context.mounted) return;
                        _toast(context, saved ? 'تم طلب حفظ الوثيقة.' : 'لم يتم حفظ الوثيقة.');
                      } catch (_) {
                        if (context.mounted) _toast(context, 'تعذر حفظ الوثيقة على هذا الجهاز.', error: true);
                      }
                    },
                  ),
                ]),
              );
            },
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إغلاق'))],
      ),
    );
  }

  Future<void> _approve(BuildContext context, AdminDocumentModel document, Future<void> Function() reload) async {
    try {
      await widget.service.reviewDocument(document.id, approve: true);
      if (!context.mounted) return;
      _toast(context, 'تم اعتماد الوثيقة وإشعار المندوب.');
      await reload();
    } catch (error) {
      if (context.mounted) _toast(context, error.toString(), error: true);
    }
  }

  Future<void> _reject(BuildContext context, AdminDocumentModel document, Future<void> Function() reload) async {
    final reason = await _promptText(context, 'سبب رفض الوثيقة', hint: 'سيظهر للمندوب ويُسجّل في التدقيق.');
    if (reason == null || !context.mounted) return;
    try {
      await widget.service.reviewDocument(document.id, approve: false, reason: reason);
      if (!context.mounted) return;
      _toast(context, 'تم رفض الوثيقة وإخراج المندوب من قائمة المتاحين.');
      await reload();
    } catch (error) {
      if (context.mounted) _toast(context, error.toString(), error: true);
    }
  }
}

// --------------------------------------------------------------------- safety
class _SafetyTab extends StatefulWidget {
  const _SafetyTab({required this.service});
  final AdminDeliveryOpsService service;

  @override
  State<_SafetyTab> createState() => _SafetyTabState();
}

class _SafetyTabState extends State<_SafetyTab> {
  String _status = '';

  @override
  Widget build(BuildContext context) => _OpsPanel<OpsPage<AdminSafetyIncidentModel>>(
        loader: () => widget.service.safetyIncidents(status: _status),
        filters: [
          for (final option in const <(String, String)>[
            ('', 'الكل'),
            ('open', 'مفتوحة'),
            ('investigating', 'قيد التحقيق'),
            ('resolved', 'تم الحل'),
            ('dismissed', 'مستبعدة'),
          ])
            ChoiceChip(
              label: Text(option.$2),
              selected: _status == option.$1,
              onSelected: (_) => setState(() => _status = option.$1),
            ),
        ],
        builder: (context, page, reload) {
          final open = (page.meta['open'] as num?)?.toInt() ?? 0;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _OpsHeader(
              title: 'بلاغات الأمان',
              subtitle: '$open بلاغ يحتاج متابعة من أصل ${page.total}',
              icon: Icons.health_and_safety_outlined,
            ),
            const SizedBox(height: 14),
            if (page.items.isEmpty)
              const _Empty('لا توجد بلاغات أمان في هذا الفلتر.')
            else
              ...page.items.map((incident) => Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: const Color(AppColors.error).withOpacity(.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.warning_amber_rounded, color: Color(AppColors.error)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(incident.incidentTypeLabel ?? incident.incidentType,
                                  style: const TextStyle(fontWeight: FontWeight.w800)),
                              const SizedBox(height: 3),
                              Text(
                                '${incident.driverName ?? 'مندوب'} • ${incident.driverPhone ?? 'بدون رقم'} • ${_dateTime(incident.createdAt)}',
                                style: const TextStyle(color: Color(AppColors.textSecondary), fontSize: 12.5),
                              ),
                            ]),
                          ),
                          _Chip(
                            label: incident.status,
                            color: incident.isOpen ? const Color(AppColors.error) : const Color(AppColors.success),
                          ),
                        ]),
                        if (incident.description != null && incident.description!.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(incident.description!, maxLines: 4, overflow: TextOverflow.ellipsis),
                        ],
                        const SizedBox(height: 10),
                        Wrap(spacing: 10, runSpacing: 8, alignment: WrapAlignment.end, children: [
                          if (incident.latitude != null && incident.longitude != null)
                            _Chip(
                              label:
                                  'الموقع: ${incident.latitude!.toStringAsFixed(4)}, ${incident.longitude!.toStringAsFixed(4)}',
                              color: const Color(AppColors.textSecondary),
                            ),
                          if (incident.deliveryId != null)
                            _Chip(label: 'توصيلة #${incident.deliveryId}', color: const Color(AppColors.textSecondary)),
                          if (incident.hasAttachment)
                            const _Chip(label: 'مرفق متوفر', color: Color(AppColors.brandBurgundy)),
                        ]),
                        if (incident.isOpen) ...[
                          const SizedBox(height: 6),
                          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                            TextButton(
                              onPressed: () => _update(context, incident, 'dismissed', reload),
                              child: const Text('استبعاد'),
                            ),
                            const SizedBox(width: 6),
                            OutlinedButton(
                              onPressed: () => _update(context, incident, 'investigating', reload),
                              child: const Text('فتح تحقيق'),
                            ),
                            const SizedBox(width: 6),
                            FilledButton(
                              onPressed: () => _update(context, incident, 'resolved', reload),
                              child: const Text('تم الحل'),
                            ),
                          ]),
                        ],
                      ]),
                    ),
                  )),
          ]);
        },
      );

  Future<void> _update(
      BuildContext context, AdminSafetyIncidentModel incident, String status, Future<void> Function() reload) async {
    try {
      await widget.service.updateIncident(incident.id, status);
      if (!context.mounted) return;
      _toast(context, 'تم تحديث حالة البلاغ.');
      await reload();
    } catch (error) {
      if (context.mounted) _toast(context, error.toString(), error: true);
    }
  }
}

// -------------------------------------------------------------------- support
class _SupportTab extends StatefulWidget {
  const _SupportTab({required this.service});
  final AdminDeliveryOpsService service;

  @override
  State<_SupportTab> createState() => _SupportTabState();
}

class _SupportTabState extends State<_SupportTab> {
  String _status = 'open';

  @override
  Widget build(BuildContext context) => _OpsPanel<OpsPage<AdminSupportTicketModel>>(
        loader: () => widget.service.supportTickets(status: _status),
        filters: [
          for (final option in const <(String, String)>[
            ('open', 'مفتوحة'),
            ('in_progress', 'قيد المعالجة'),
            ('resolved', 'تم الحل'),
            ('closed', 'مغلقة'),
            ('', 'الكل'),
          ])
            ChoiceChip(
              label: Text(option.$2),
              selected: _status == option.$1,
              onSelected: (_) => setState(() => _status = option.$1),
            ),
        ],
        builder: (context, page, reload) {
          final open = (page.meta['open'] as num?)?.toInt() ?? 0;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _OpsHeader(
              title: 'صندوق دعم المندوبين',
              subtitle: '$open تذكرة مفتوحة • ${page.total} ضمن هذا الفلتر',
              icon: Icons.support_agent_outlined,
            ),
            const SizedBox(height: 14),
            if (page.items.isEmpty)
              const _Empty('لا توجد تذاكر في هذا الفلتر.')
            else
              ...page.items.map((ticket) => Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(
                            child: Text(
                              '${ticket.ticketNumber ?? '#${ticket.id}'} • ${ticket.subject ?? ticket.categoryLabel ?? ''}',
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                          _Chip(
                            label: ticket.statusLabel ?? ticket.status,
                            color: ticket.isOpen ? const Color(AppColors.warmGold) : const Color(AppColors.success),
                          ),
                        ]),
                        const SizedBox(height: 4),
                        Text(
                          '${ticket.driverName ?? 'مندوب'} • ${ticket.categoryLabel ?? ticket.category ?? ''} • '
                          '${ticket.messagesCount} رسالة',
                          style: const TextStyle(color: Color(AppColors.textSecondary), fontSize: 12.5),
                        ),
                        if (ticket.description != null && ticket.description!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(ticket.description!, maxLines: 3, overflow: TextOverflow.ellipsis),
                        ],
                        const SizedBox(height: 8),
                        Row(children: [
                          TextButton.icon(
                            onPressed: () => _reply(context, ticket, reload),
                            icon: const Icon(Icons.reply, size: 18),
                            label: const Text('رد'),
                          ),
                          const Spacer(),
                          if (ticket.status != 'resolved' && ticket.status != 'closed')
                            OutlinedButton(
                              onPressed: () => _close(context, ticket, reload),
                              child: const Text('إغلاق التذكرة'),
                            ),
                        ]),
                      ]),
                    ),
                  )),
          ]);
        },
      );

  Future<void> _reply(BuildContext context, AdminSupportTicketModel ticket, Future<void> Function() reload) async {
    final message = await _promptText(context, 'رد على ${ticket.driverName ?? 'المندوب'}', hint: 'اكتب الرد…');
    if (message == null || !context.mounted) return;
    try {
      await widget.service.replyToTicket(ticket.id, message);
      if (!context.mounted) return;
      _toast(context, 'تم إرسال الرد وإشعار المندوب.');
      await reload();
    } catch (error) {
      if (context.mounted) _toast(context, error.toString(), error: true);
    }
  }

  Future<void> _close(BuildContext context, AdminSupportTicketModel ticket, Future<void> Function() reload) async {
    try {
      await widget.service.updateTicket(ticket.id, 'closed');
      if (!context.mounted) return;
      _toast(context, 'تم إغلاق التذكرة.');
      await reload();
    } catch (error) {
      if (context.mounted) _toast(context, error.toString(), error: true);
    }
  }
}

// -------------------------------------------------------------------- payouts
class _PayoutsTab extends StatefulWidget {
  const _PayoutsTab({required this.service});
  final AdminDeliveryOpsService service;

  @override
  State<_PayoutsTab> createState() => _PayoutsTabState();
}

class _PayoutsTabState extends State<_PayoutsTab> {
  String _status = 'pending';

  @override
  Widget build(BuildContext context) => _OpsPanel<OpsPage<AdminPayoutModel>>(
        loader: () => widget.service.payouts(status: _status),
        filters: [
          for (final option in const <(String, String)>[
            ('pending', 'قيد المراجعة'),
            ('processing', 'قيد التحويل'),
            ('paid', 'تم التحويل'),
            ('rejected', 'مرفوضة'),
            ('', 'الكل'),
          ])
            ChoiceChip(
              label: Text(option.$2),
              selected: _status == option.$1,
              onSelected: (_) => setState(() => _status = option.$1),
            ),
        ],
        builder: (context, page, reload) {
          final pendingTotal = (page.meta['pending_total'] as num?)?.toDouble() ?? 0;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _OpsHeader(
              title: 'طلبات تحويل الأرباح',
              subtitle: '${_money(pendingTotal)} بانتظار الصرف • ${page.total} طلب في هذا الفلتر',
              icon: Icons.account_balance_outlined,
            ),
            const SizedBox(height: 14),
            if (page.items.isEmpty)
              const _Empty('لا توجد طلبات تحويل في هذا الفلتر.')
            else
              ...page.items.map((payout) => Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(_money(payout.netAmount),
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                              const SizedBox(height: 3),
                              Text(
                                '${payout.driverName ?? 'مندوب'} • ${payout.driverPhone ?? 'بدون رقم'}',
                                style: const TextStyle(color: Color(AppColors.textSecondary), fontSize: 12.5),
                              ),
                            ]),
                          ),
                          _Chip(
                            label: payout.statusLabel ?? payout.status,
                            color: switch (payout.status) {
                              'paid' => const Color(AppColors.success),
                              'rejected' => const Color(AppColors.error),
                              _ => const Color(AppColors.warmGold),
                            },
                          ),
                        ]),
                        const SizedBox(height: 8),
                        Text(
                          'المبلغ ${_money(payout.amount)} • الرسوم ${_money(payout.fee)}'
                          '${payout.method != null ? ' • ${payout.method}' : ''}'
                          ' • طُلب ${_dateTime(payout.requestedAt)}',
                          style: const TextStyle(color: Color(AppColors.textSecondary), fontSize: 12.5),
                        ),
                        if (payout.failureReason != null && payout.failureReason!.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text('سبب الرفض: ${payout.failureReason}',
                              style: const TextStyle(color: Color(AppColors.error), fontSize: 12.5)),
                        ],
                        if (payout.isPending) ...[
                          const SizedBox(height: 6),
                          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                            TextButton(
                              onPressed: () => _decide(context, payout, 'rejected', reload),
                              style: TextButton.styleFrom(foregroundColor: const Color(AppColors.error)),
                              child: const Text('رفض'),
                            ),
                            const SizedBox(width: 6),
                            if (payout.status == 'pending')
                              OutlinedButton(
                                onPressed: () => _decide(context, payout, 'processing', reload),
                                child: const Text('بدء التحويل'),
                              ),
                            const SizedBox(width: 6),
                            FilledButton(
                              onPressed: () => _decide(context, payout, 'paid', reload),
                              child: const Text('تأكيد الصرف'),
                            ),
                          ]),
                        ],
                      ]),
                    ),
                  )),
          ]);
        },
      );

  Future<void> _decide(
      BuildContext context, AdminPayoutModel payout, String status, Future<void> Function() reload) async {
    String reason = '';
    if (status == 'rejected') {
      final entered = await _promptText(context, 'سبب رفض التحويل', hint: 'سيظهر للمندوب.');
      if (entered == null || !context.mounted) return;
      reason = entered;
    } else {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(status == 'paid' ? 'تأكيد صرف ${_money(payout.netAmount)}' : 'بدء التحويل'),
          content: const Text('العملية نهائية ولا يمكن الرجوع عنها. تأكد من تنفيذ التحويل فعليًا قبل التأكيد.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('تأكيد')),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
    }
    try {
      await widget.service.reviewPayout(payout.id, status, reason: reason);
      if (!context.mounted) return;
      _toast(context, 'تم تحديث طلب التحويل.');
      await reload();
    } catch (error) {
      if (context.mounted) _toast(context, error.toString(), error: true);
    }
  }
}

// -------------------------------------------------------------------- rewards
class _RewardsTab extends StatefulWidget {
  const _RewardsTab({required this.service});
  final AdminDeliveryOpsService service;

  @override
  State<_RewardsTab> createState() => _RewardsTabState();
}

class _RewardsTabState extends State<_RewardsTab> {
  @override
  Widget build(BuildContext context) => _OpsPanel<List<AdminRewardModel>>(
        loader: () => widget.service.rewards(),
        builder: (context, rewards, reload) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _OpsHeader(
            title: 'مكافآت المندوبين',
            subtitle: '${rewards.length} حملة/مكافأة مسجّلة',
            icon: Icons.emoji_events_outlined,
            action: FilledButton.icon(
              onPressed: () => _create(context, reload),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('مكافأة جديدة'),
            ),
          ),
          const SizedBox(height: 14),
          if (rewards.isEmpty)
            const _Empty('لم تُمنح أي مكافأة بعد.')
          else
            ...rewards.map((reward) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(
                          child: Text(reward.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                        ),
                        _Chip(label: _money(reward.amount), color: const Color(AppColors.success)),
                      ]),
                      const SizedBox(height: 4),
                      Text(
                        '${reward.driverName ?? 'مندوب'} • ${reward.type ?? ''}'
                        '${reward.awardedAt != null ? ' • مُنحت ${_dateTime(reward.awardedAt)}' : ''}',
                        style: const TextStyle(color: Color(AppColors.textSecondary), fontSize: 12.5),
                      ),
                      if (reward.target > 0) ...[
                        const SizedBox(height: 8),
                        LinearProgressIndicator(value: reward.ratio, minHeight: 6),
                        const SizedBox(height: 4),
                        Text('${reward.progress.toStringAsFixed(0)} / ${reward.target.toStringAsFixed(0)}',
                            style: const TextStyle(fontSize: 11.5, color: Color(AppColors.textSecondary))),
                      ],
                    ]),
                  ),
                )),
        ]),
      );

  Future<void> _create(BuildContext context, Future<void> Function() reload) async {
    final title = await _promptText(context, 'عنوان المكافأة', hint: 'مثال: مكافأة 50 توصيلة');
    if (title == null || !context.mounted) return;
    final driverIdRaw = await _promptText(context, 'رقم المندوب', hint: 'معرّف المندوب في النظام');
    if (driverIdRaw == null || !context.mounted) return;
    final amountRaw = await _promptText(context, 'قيمة المكافأة', hint: 'مثال: 100');
    if (amountRaw == null || !context.mounted) return;

    final driverId = int.tryParse(driverIdRaw);
    final amount = double.tryParse(amountRaw);
    if (driverId == null || amount == null) {
      _toast(context, 'أدخل رقم مندوب ومبلغًا صحيحين.', error: true);
      return;
    }
    try {
      await widget.service.createReward(driverId: driverId, title: title, amount: amount);
      if (!context.mounted) return;
      _toast(context, 'تم إنشاء المكافأة وإشعار المندوب.');
      await reload();
    } catch (error) {
      if (context.mounted) _toast(context, error.toString(), error: true);
    }
  }
}
