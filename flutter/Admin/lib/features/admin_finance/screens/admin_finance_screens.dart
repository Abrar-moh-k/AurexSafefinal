import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../controllers/admin_finance_controllers.dart';
import '../models/admin_finance_models.dart';
import '../controllers/admin_finance_extra_controllers.dart';

class ManagePaymentsScreen extends StatefulWidget {
  const ManagePaymentsScreen({super.key});

  @override
  State<ManagePaymentsScreen> createState() => _ManagePaymentsScreenState();
}

class _ManagePaymentsScreenState extends State<ManagePaymentsScreen> {
  late final AdminPaymentsController _controller;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller = AdminPaymentsController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.load();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _resetFilters() {
    _search.clear();
    _controller.search = '';
    _controller.status = null;
    _controller.load(page: 1);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        final data = _controller.pageData;
        if (_controller.state == AdminFinanceState.loading && data == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_controller.state == AdminFinanceState.error && data == null) {
          return _FinanceError(
            message: _controller.errorMessage ?? 'تعذر تحميل المدفوعات.',
            retry: () => _controller.load(),
          );
        }
        if (data == null) {
          return _FinanceError(
            message: 'لا توجد بيانات مدفوعات.',
            retry: () => _controller.load(),
          );
        }

        final hasActiveFilter = _search.text.trim().isNotEmpty || (_controller.status?.isNotEmpty ?? false);

        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _FinanceTitle(
                title: 'المدفوعات',
                subtitle: 'عرض عمليات الدفع ومتابعة الحالات دون تنفيذ استرداد مباشر',
              ),
              _FinanceStats(stats: data.stats),
              const SizedBox(height: 18),
              _PaymentFilters(
                controller: _controller,
                search: _search,
                onApply: () {
                  _controller.search = _search.text.trim();
                  _controller.load(page: 1);
                },
                onReset: hasActiveFilter ? _resetFilters : null,
              ),
              const SizedBox(height: 18),
              Card(
                child: data.items.isEmpty
                    ? _FinanceEmpty(
                        icon: Icons.receipt_long_outlined,
                        text: 'لا توجد عمليات دفع مطابقة.',
                        subtitle: hasActiveFilter
                            ? 'جرّب تعديل كلمات البحث أو تغيير حالة الدفع أو إعادة تعيين الفلاتر.'
                            : 'ستظهر عمليات الدفع الجديدة هنا فور تسجيلها في النظام.',
                        actionLabel: hasActiveFilter ? 'إعادة تعيين الفلاتر' : null,
                        onAction: hasActiveFilter ? _resetFilters : null,
                      )
                    : Column(
                        children: [
                          for (var i = 0; i < data.items.length; i++) ...[
                            _PaymentRow(
                              item: data.items[i],
                              onOpen: () => _open(data.items[i].id),
                            ),
                            if (i < data.items.length - 1) const Divider(height: 1),
                          ],
                        ],
                      ),
              ),
              _FinancePagination(
                meta: data.meta,
                onPage: (page) => _controller.load(page: page),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _open(int id) async {
    await _controller.open(id);
    if (!mounted || _controller.selected == null) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _PaymentDetails(
        item: _controller.selected!,
        onClose: () => Navigator.of(context).pop(),
        onVerify: () async {
          final ok = await _controller.verifySelected(note: 'تمت المراجعة من لوحة الإدارة.');
          if (!mounted) return;
          Navigator.of(context).pop();
          if (ok) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('تم اعتماد التحويل البنكي.')),
            );
          }
        },
        onReject: () async {
          final note = await _askRejectionNote();
          if (!mounted || note == null || note.trim().isEmpty) return;
          final ok = await _controller.rejectSelected(note: note.trim());
          if (!mounted) return;
          Navigator.of(context).pop();
          if (ok) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('تم رفض التحويل البنكي.')),
            );
          }
        },
      ),
    );
  }

  Future<String?> _askRejectionNote() async {
    final noteController = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('سبب رفض التحويل'),
          content: TextField(
            controller: noteController,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(hintText: 'اكتب سببًا واضحًا للعميل'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(noteController.text),
              child: const Text('رفض'),
            ),
          ],
        ),
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => noteController.dispose());
    return value;
  }
}

class _PaymentFilters extends StatelessWidget {
  const _PaymentFilters({
    required this.controller,
    required this.search,
    required this.onApply,
    this.onReset,
  });

  final AdminPaymentsController controller;
  final TextEditingController search;
  final VoidCallback onApply;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Wrap(
          spacing: 12,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 310,
              child: TextField(
                controller: search,
                onSubmitted: (_) => onApply(),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  labelText: 'ابحث برقم الطلب أو العميل',
                ),
              ),
            ),
            SizedBox(
              height: 44,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(110, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                onPressed: onApply,
                icon: const Icon(Icons.filter_alt_outlined, size: 18),
                label: const Text('تصفية'),
              ),
            ),
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: isDark ? theme.colorScheme.surfaceContainerHighest : const Color(AppColors.surface),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: theme.colorScheme.outline),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String?>(
                  value: controller.status,
                  hint: const Text('كل الحالات'),
                  items: const [
                    DropdownMenuItem<String?>(value: null, child: Text('كل الحالات')),
                    DropdownMenuItem(value: 'paid', child: Text('مدفوعة')),
                    DropdownMenuItem(value: 'pending', child: Text('معلقة')),
                    DropdownMenuItem(value: 'failed', child: Text('فاشلة')),
                    DropdownMenuItem(value: 'refunded', child: Text('مستردة')),
                  ],
                  onChanged: (value) {
                    controller.status = value;
                    controller.load(page: 1);
                  },
                ),
              ),
            ),
            if (onReset != null)
              TextButton.icon(
                onPressed: onReset,
                icon: const Icon(Icons.restart_alt, size: 18),
                label: const Text('إعادة تعيين'),
              ),
          ],
        ),
      ),
    );
  }
}

class _PaymentRow extends StatelessWidget {
  const _PaymentRow({required this.item, required this.onOpen});

  final AdminPaymentItem item;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final color = _financeStatusColor(item.status, context);
    return ListTile(
      onTap: onOpen,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      leading: CircleAvatar(
        backgroundColor: color.withOpacity(0.12),
        child: Icon(Icons.payments_outlined, color: color),
      ),
      title: Text(
        '${item.orderNumber.isEmpty ? 'دفع #${item.id}' : item.orderNumber} • ${item.customerName}',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text('${item.provider} • ${item.vendorNames.join('، ')}'),
      trailing: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            '${item.amount.toStringAsFixed(2)} ${item.currency}',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          Chip(
            label: Text(
              item.statusLabel,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
            ),
            backgroundColor: color.withOpacity(0.12),
            side: BorderSide.none,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class _PaymentDetails extends StatelessWidget {
  const _PaymentDetails({
    required this.item,
    required this.onClose,
    required this.onVerify,
    required this.onReject,
  });

  final AdminPaymentItem item;
  final VoidCallback onClose;
  final Future<void> Function() onVerify;
  final Future<void> Function() onReject;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: Text('تفاصيل الدفع #${item.id}'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _FinanceDetail('رقم الطلب', item.orderNumber),
                _FinanceDetail('العميل', item.customerName),
                _FinanceDetail('البريد', item.customerEmail),
                _FinanceDetail('التاجر', item.vendorNames.join('، ')),
                _FinanceDetail('المزود', item.provider),
                _FinanceDetail('المبلغ', '${item.amount.toStringAsFixed(2)} ${item.currency}'),
                _FinanceDetail('الحالة', item.statusLabel),
                _FinanceDetail('رمز الفشل', item.failureCode),
                _FinanceDetail('تاريخ الدفع', _financeDate(item.paidAt)),
                _FinanceDetail('إثبات التحويل', item.paymentProofUrl ?? 'غير مرفق'),
                _FinanceDetail('ملاحظة المراجعة', item.verificationNote ?? '—'),
                const SizedBox(height: 12),
                Text(
                  'هذه الشاشة للمراقبة والتدقيق فقط. عمليات الاسترداد ستضاف بعد بناء طبقة Dispute وFinance Ledger.',
                  style: TextStyle(color: muted, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
        actions: [
          if (item.provider == 'bank_transfer' && (item.status == 'pending' || item.status == 'initiated')) ...[
            TextButton(onPressed: onReject, child: const Text('رفض التحويل')),
            FilledButton(onPressed: onVerify, child: const Text('اعتماد التحويل')),
          ],
          TextButton(onPressed: onClose, child: const Text('إغلاق')),
        ],
      ),
    );
  }
}

class _FinanceTitle extends StatelessWidget {
  const _FinanceTitle({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final titleColor = isDark ? theme.colorScheme.onSurface : const Color(AppColors.brandBurgundy);
    final subtitleColor = theme.colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: titleColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: TextStyle(color: subtitleColor)),
        ],
      ),
    );
  }
}

class _FinanceStats extends StatelessWidget {
  const _FinanceStats({required this.stats});

  final AdminPaymentStats stats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final valueColor = isDark ? const Color(AppColors.warmGold) : const Color(AppColors.brandBurgundy);
    final labelColor = theme.colorScheme.onSurfaceVariant;

    final items = [
      _FinanceStatItem('الإجمالي', stats.total),
      _FinanceStatItem('مدفوعة', stats.paid),
      _FinanceStatItem('معلقة', stats.pending),
      _FinanceStatItem('فاشلة', stats.failed),
      _FinanceStatItem('المبيعات المدفوعة', stats.paidAmount.round()),
    ];

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: items
          .map(
            (item) => SizedBox(
              width: 160,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.label, style: TextStyle(fontSize: 12, color: labelColor)),
                      const SizedBox(height: 6),
                      Text(
                        '${item.value}',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: valueColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}

class _FinanceStatItem {
  const _FinanceStatItem(this.label, this.value);

  final String label;
  final int value;
}

class _FinancePagination extends StatelessWidget {
  const _FinancePagination({required this.meta, required this.onPage});

  final AdminFinancePagination meta;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            onPressed: meta.currentPage > 1 ? () => onPage(meta.currentPage - 1) : null,
            icon: const Icon(Icons.chevron_right),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              'صفحة ${meta.currentPage} من ${meta.lastPage}',
              style: TextStyle(color: muted, fontWeight: FontWeight.w600),
            ),
          ),
          IconButton(
            onPressed: meta.currentPage < meta.lastPage ? () => onPage(meta.currentPage + 1) : null,
            icon: const Icon(Icons.chevron_left),
          ),
        ],
      ),
    );
  }
}

class _FinanceDetail extends StatelessWidget {
  const _FinanceDetail(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 115,
              child: Text('$label:', style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            Expanded(child: Text(value.isEmpty ? 'غير متوفر' : value)),
          ],
        ),
      );
}

class _FinanceEmpty extends StatelessWidget {
  const _FinanceEmpty({
    required this.text,
    this.subtitle,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
  });

  final String text;
  final String? subtitle;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = isDark ? const Color(AppColors.warmGold) : const Color(AppColors.brandBurgundy);
    final badgeBg = accent.withOpacity(0.10);
    final muted = theme.colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 44),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: badgeBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 28, color: accent),
              ),
              const SizedBox(height: 14),
              Text(
                text,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 6),
                Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: muted),
                ),
              ],
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: onAction,
                  icon: const Icon(Icons.restart_alt, size: 18),
                  label: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FinanceError extends StatelessWidget {
  const _FinanceError({required this.message, required this.retry});

  final String message;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Color(AppColors.error), size: 42),
              const SizedBox(height: 10),
              Text(message),
              const SizedBox(height: 12),
              FilledButton(onPressed: retry, child: const Text('إعادة المحاولة')),
            ],
          ),
        ),
      ),
    );
  }
}

Color _financeStatusColor(String status, BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return {
        'paid': const Color(AppColors.success),
        'failed': const Color(AppColors.error),
        'refunded': isDark ? const Color(AppColors.warmGold) : const Color(AppColors.brandBurgundy),
        'pending': const Color(AppColors.warmGold),
      }[status] ??
      (isDark ? const Color(AppColors.warmGold) : const Color(AppColors.brandBurgundy));
}

String _financeDate(DateTime? value) => value == null
    ? 'غير محدد'
    : '${value.year}/${value.month.toString().padLeft(2, '0')}/${value.day.toString().padLeft(2, '0')}';

class ManageCommissionRulesScreen extends StatefulWidget {
  const ManageCommissionRulesScreen({super.key});

  @override
  State<ManageCommissionRulesScreen> createState() => _ManageCommissionRulesScreenState();
}

class _ManageCommissionRulesScreenState extends State<ManageCommissionRulesScreen> {
  late final AdminFinanceExtraController controller;

  @override
  void initState() {
    super.initState();
    controller = AdminFinanceExtraController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) controller.loadRules();
    });
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final iconColor = isDark ? const Color(AppColors.warmGold) : const Color(AppColors.brandBurgundy);

    return AnimatedBuilder(
      animation: controller,
      builder: (_, __) {
        if (controller.state == FinanceExtraState.loading && controller.rules.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _FinanceTitle(
                title: 'قواعد العمولات',
                subtitle: 'قواعد مرنة للمنتجات والخدمات مع تسجيل كل تغيير',
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  onPressed: _create,
                  icon: const Icon(Icons.add),
                  label: const Text('إضافة قاعدة'),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: controller.rules.isEmpty
                    ? const _FinanceEmpty(
                        icon: Icons.percent,
                        text: 'لا توجد قواعد عمولة بعد.',
                        subtitle: 'يمكنك إضافة قاعدة جديدة لتحديد نسب المنتجات والخدمات.',
                      )
                    : Column(
                        children: controller.rules
                            .map(
                              (rule) => ListTile(
                                leading: Icon(Icons.percent, color: iconColor),
                                title: Text(
                                  rule.name,
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                                subtitle: Text(
                                  'منتجات ${rule.productRate}% • خدمات ${rule.serviceRate}% • ${rule.scopeType}',
                                ),
                                trailing: Chip(label: Text(rule.status)),
                              ),
                            )
                            .toList(),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _create() async {
    final name = TextEditingController();
    final product = TextEditingController(text: '5');
    final service = TextEditingController(text: '5');
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('قاعدة عمولة جديدة'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم القاعدة')),
              const SizedBox(height: 10),
              TextField(
                controller: product,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'نسبة المنتجات %'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: service,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'نسبة الخدمات %'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    if (result == true && name.text.trim().isNotEmpty && mounted) {
      await controller.createRule(
        name: name.text.trim(),
        productRate: double.tryParse(product.text) ?? 0,
        serviceRate: double.tryParse(service.text) ?? 0,
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      name.dispose();
      product.dispose();
      service.dispose();
    });
  }
}

class ManageCommissionEntriesScreen extends StatefulWidget {
  const ManageCommissionEntriesScreen({super.key});

  @override
  State<ManageCommissionEntriesScreen> createState() => _ManageCommissionEntriesScreenState();
}

class _ManageCommissionEntriesScreenState extends State<ManageCommissionEntriesScreen> {
  late final AdminFinanceExtraController controller;

  @override
  void initState() {
    super.initState();
    controller = AdminFinanceExtraController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) controller.loadEntries();
    });
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final iconColor = isDark ? const Color(AppColors.warmGold) : const Color(AppColors.brandBurgundy);

    return AnimatedBuilder(
      animation: controller,
      builder: (_, __) => SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _FinanceTitle(
              title: 'دفتر العمولات',
              subtitle: 'قيد حصة المنصة والتاجر لكل عملية',
            ),
            Card(
              child: controller.entries.isEmpty
                  ? const _FinanceEmpty(
                      icon: Icons.receipt_long_outlined,
                      text: 'لا توجد قيود عمولة محسوبة.',
                      subtitle: 'ستظهر قيود العمولات هنا بعد إتمام الطلبات والخدمات.',
                    )
                  : Column(
                      children: controller.entries
                          .map(
                            (entry) => ListTile(
                              leading: Icon(Icons.receipt_long_outlined, color: iconColor),
                              title: Text(
                                entry.vendorName.isEmpty ? 'تاجر غير محدد' : entry.vendorName,
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              subtitle: Text(
                                'إجمالي ${entry.grossAmount.toStringAsFixed(2)} • منصة ${entry.platformAmount.toStringAsFixed(2)} • تاجر ${entry.vendorAmount.toStringAsFixed(2)}',
                              ),
                              trailing: Text(entry.status),
                            ),
                          )
                          .toList(),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class ManageWalletsScreen extends StatefulWidget {
  const ManageWalletsScreen({super.key});

  @override
  State<ManageWalletsScreen> createState() => _ManageWalletsScreenState();
}

class _ManageWalletsScreenState extends State<ManageWalletsScreen> {
  late final AdminFinanceExtraController controller;

  @override
  void initState() {
    super.initState();
    controller = AdminFinanceExtraController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) controller.loadWallets();
    });
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final iconColor = isDark ? const Color(AppColors.warmGold) : const Color(AppColors.brandBurgundy);

    return AnimatedBuilder(
      animation: controller,
      builder: (_, __) => SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _FinanceTitle(
              title: 'محافظ التجار',
              subtitle: 'عرض الأرصدة والمستحقات والتاريخ المالي دون تنفيذ سحب مباشر',
            ),
            Card(
              child: controller.wallets.isEmpty
                  ? const _FinanceEmpty(
                      icon: Icons.account_balance_wallet_outlined,
                      text: 'لا توجد محافظ منشأة بعد.',
                      subtitle: 'يتم إنشاء المحافظ تلقائياً لحسابات التجار النشطة.',
                    )
                  : Column(
                      children: controller.wallets
                          .map(
                            (wallet) => ListTile(
                              leading: Icon(Icons.account_balance_wallet_outlined, color: iconColor),
                              title: Text(
                                wallet.vendorName,
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              subtitle: Text(
                                'معلّق ${wallet.pendingBalance.toStringAsFixed(2)} • أرباح ${wallet.lifetimeEarnings.toStringAsFixed(2)}',
                              ),
                              trailing: Text(
                                '${wallet.balance.toStringAsFixed(2)} ${wallet.currency}',
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          )
                          .toList(),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class ManageDisputesScreen extends StatefulWidget {
  const ManageDisputesScreen({super.key});

  @override
  State<ManageDisputesScreen> createState() => _ManageDisputesScreenState();
}

class _ManageDisputesScreenState extends State<ManageDisputesScreen> {
  late final AdminFinanceExtraController controller;

  @override
  void initState() {
    super.initState();
    controller = AdminFinanceExtraController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) controller.loadDisputes();
    });
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (_, __) => SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _FinanceTitle(
              title: 'النزاعات',
              subtitle: 'إدارة الحالات والقرارات مع منع الانتقالات غير المسموحة',
            ),
            Card(
              child: controller.disputes.isEmpty
                  ? const _FinanceEmpty(
                      icon: Icons.gavel_outlined,
                      text: 'لا توجد نزاعات مفتوحة.',
                      subtitle: 'جميع الطلبات والخدمات تسير بدون نزاعات نشطة حالياً.',
                    )
                  : Column(
                      children: controller.disputes
                          .map(
                            (dispute) => ListTile(
                              leading: Icon(
                                Icons.gavel_outlined,
                                color: dispute.priority == 'urgent'
                                    ? const Color(AppColors.error)
                                    : const Color(AppColors.warmGold),
                              ),
                              title: Text(
                                '${dispute.caseNumber} • ${dispute.customerName}',
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              subtitle: Text(
                                '${dispute.vendorName} • استرداد ${dispute.refundAmount.toStringAsFixed(2)}',
                              ),
                              trailing: DropdownButton<String>(
                                value: dispute.status,
                                items: const [
                                  DropdownMenuItem(value: 'new', child: Text('جديد')),
                                  DropdownMenuItem(value: 'under_review', child: Text('قيد المراجعة')),
                                  DropdownMenuItem(value: 'resolved', child: Text('محلول')),
                                  DropdownMenuItem(value: 'closed', child: Text('مغلق')),
                                ],
                                onChanged: (value) {
                                  if (value != null) controller.updateDispute(dispute.id, value);
                                },
                              ),
                            ),
                          )
                          .toList(),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
