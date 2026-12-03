import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../controllers/admin_management_controllers.dart';
import '../models/admin_management_models.dart';
import '../services/admin_management_services.dart';

class ManageUsersScreen extends StatefulWidget {
  const ManageUsersScreen({super.key});
  @override
  State<ManageUsersScreen> createState() => _ManageUsersScreenState();
}

class _ManageUsersScreenState extends State<ManageUsersScreen> {
  late final AdminUsersController _controller;
  final _search = TextEditingController();
  @override
  void initState() {
    super.initState();
    _controller = AdminUsersController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load());
  }

  @override
  void dispose() {
    _search.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        final data = _controller.pageData;
        if (_controller.state == AdminListState.loading && data == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_controller.state == AdminListState.error && data == null) {
          return _Error(message: _controller.errorMessage ?? 'تعذر التحميل.', retry: () => _controller.load());
        }
        return _content(context, data!);
      });

  Widget _content(BuildContext context, AdminUsersPage data) => SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const _PageTitle(title: 'إدارة المستخدمين', subtitle: 'إدارة العملاء والتجار وحالات الحسابات'),
        _StatsRow(items: [
          ('الإجمالي', data.stats.total, Icons.people_outline, const Color(AppColors.vendorWine)),
          ('العملاء', data.stats.customers, Icons.person_outline, const Color(AppColors.success)),
          ('التجار', data.stats.vendors, Icons.storefront_outlined, const Color(AppColors.orange)),
          ('النشطون', data.stats.active, Icons.check_circle_outline, const Color(AppColors.vendorWine)),
          ('الموقوفون', data.stats.suspended, Icons.pause_circle_outline, const Color(AppColors.error))
        ]),
        const SizedBox(height: 18),
        _FilterBar(
            search: _search,
            onSearch: () {
              _controller.search = _search.text;
              _controller.load();
            },
            filters: [
              DropdownButton<String?>(
                  value: _controller.role,
                  hint: const Text('الدور'),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('كل الأدوار')),
                    DropdownMenuItem(value: 'customer', child: Text('العملاء')),
                    DropdownMenuItem(value: 'vendor', child: Text('التجار'))
                  ],
                  onChanged: (value) {
                    _controller.role = value;
                    _controller.load();
                  }),
              DropdownButton<String?>(
                  value: _controller.status,
                  hint: const Text('الحالة'),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('كل الحالات')),
                    DropdownMenuItem(value: 'active', child: Text('نشط')),
                    DropdownMenuItem(value: 'suspended', child: Text('موقوف')),
                    DropdownMenuItem(value: 'pending', child: Text('قيد المراجعة'))
                  ],
                  onChanged: (value) {
                    _controller.status = value;
                    _controller.load();
                  })
            ]),
        const SizedBox(height: 18),
        Card(
            child: _controller.state == AdminListState.loading
                ? const LinearProgressIndicator()
                : data.items.isEmpty
                    ? const _Empty(text: 'لا يوجد مستخدمون مطابقون للفلاتر.')
                    : Column(
                        children: data.items
                            .map((item) =>
                                _UserRow(item: item, onOpen: () => _open(item.id), onToggle: () => _changeStatus(item)))
                            .toList())),
        _Pagination(meta: data.meta, onPage: (page) => _controller.load(page: page))
      ]));

  Future<void> _open(int id) async {
    await _controller.open(id);
    if (!mounted || _controller.selected == null) return;
    showDialog(
        context: context,
        builder: (_) => _UserDetails(user: _controller.selected!, onClose: () => Navigator.pop(context)));
  }

  Future<void> _changeStatus(AdminUserModel user) async {
    final next = user.status == 'suspended' ? 'active' : 'suspended';
    final reason = await _reasonDialog(context, next == 'suspended' ? 'سبب إيقاف المستخدم' : 'سبب التفعيل',
        required: next == 'suspended');
    if (next == 'suspended' && reason == null) return;
    await _controller.updateStatus(user.id, next, reason: reason);
  }
}

class ManageVendorsScreen extends StatefulWidget {
  const ManageVendorsScreen({super.key});
  @override
  State<ManageVendorsScreen> createState() => _ManageVendorsScreenState();
}

class _ManageVendorsScreenState extends State<ManageVendorsScreen> {
  late final AdminVendorsController _controller;
  final _search = TextEditingController();
  @override
  void initState() {
    super.initState();
    _controller = AdminVendorsController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load());
  }

  @override
  void dispose() {
    _search.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        final data = _controller.pageData;
        if (_controller.state == AdminListState.loading && data == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_controller.state == AdminListState.error && data == null) {
          return _Error(message: _controller.errorMessage ?? 'تعذر التحميل.', retry: () => _controller.load());
        }
        return _content(context, data!);
      });
  Widget _content(BuildContext context, AdminVendorsPage data) => SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const _PageTitle(title: 'إدارة التجار', subtitle: 'مراجعة واعتماد متاجر AurexSafe'),
        _StatsRow(items: [
          ('الإجمالي', data.stats.total, Icons.people_outline, const Color(AppColors.vendorWine)),
          ('قيد المراجعة', data.stats.pending, Icons.schedule, const Color(AppColors.orange)),
          ('المعتمدون', data.stats.active, Icons.check_circle_outline, const Color(AppColors.success)),
          ('المرفوضون', data.stats.rejected, Icons.cancel_outlined, const Color(AppColors.error)),
          ('الموقوفون', data.stats.suspended, Icons.pause_circle_outline, const Color(0xFF566573))
        ]),
        const SizedBox(height: 18),
        _FilterBar(
            search: _search,
            onSearch: () {
              _controller.search = _search.text;
              _controller.load();
            },
            filters: [
              DropdownButton<String?>(
                  value: _controller.status,
                  hint: const Text('الحالة'),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('كل الحالات')),
                    DropdownMenuItem(value: 'pending', child: Text('قيد المراجعة')),
                    DropdownMenuItem(value: 'active', child: Text('معتمد')),
                    DropdownMenuItem(value: 'rejected', child: Text('مرفوض')),
                    DropdownMenuItem(value: 'suspended', child: Text('موقوف'))
                  ],
                  onChanged: (value) {
                    _controller.status = value;
                    _controller.load();
                  })
            ]),
        const SizedBox(height: 18),
        Card(
            child: _controller.state == AdminListState.loading
                ? const LinearProgressIndicator()
                : data.items.isEmpty
                    ? const _Empty(text: 'لا يوجد تجار مطابقون للفلاتر.')
                    : Column(
                        children: data.items
                            .map((item) => _VendorRow(
                                item: item, onOpen: () => _open(item.id), onAction: (action) => _action(item, action)))
                            .toList())),
        _Pagination(meta: data.meta, onPage: (page) => _controller.load(page: page))
      ]));
  Future<void> _open(int id) async {
    await _controller.open(id);
    if (!mounted || _controller.selected == null) return;
    showDialog(
      context: context,
      builder: (_) => AnimatedBuilder(
        animation: _controller,
        builder: (ctx, __) => _VendorDetails(
          vendor: _controller.selected!,
          controller: _controller,
          onClose: () => Navigator.pop(ctx),
        ),
      ),
    );
  }

  Future<void> _action(AdminVendorModel vendor, String action) async {
    String? reason;
    if (action == 'reject' || action == 'suspend') {
      reason = await _reasonDialog(context, action == 'reject' ? 'سبب رفض التاجر' : 'سبب إيقاف التاجر', required: true);
      if (reason == null) return;
    }
    await _controller.action(vendor.id, action, reason: reason);
  }
}

class _PageTitle extends StatelessWidget {
  const _PageTitle({required this.title, required this.subtitle});
  final String title, subtitle;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: Theme.of(context)
                  .textTheme
                  .headlineMedium
                  ?.copyWith(fontWeight: FontWeight.w800, color: const Color(AppColors.darkBlue))),
          const SizedBox(height: 5),
          Text(subtitle, style: const TextStyle(color: Color(AppColors.textSecondary))),
        ],
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.items});
  final List<(String, int, IconData, Color)> items;
  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: items.map((item) {
        return SizedBox(
          width: 185,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  CircleAvatar(
                      backgroundColor: item.$4.withOpacity(.12), child: Icon(item.$3, color: item.$4, size: 20)),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(item.$1, style: const TextStyle(fontSize: 12, color: Color(AppColors.textSecondary))),
                    const SizedBox(height: 3),
                    Text('${item.$2}',
                        style: const TextStyle(
                            fontSize: 21, fontWeight: FontWeight.w800, color: Color(AppColors.darkBlue)))
                  ])),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.search, required this.onSearch, required this.filters});
  final TextEditingController search;
  final VoidCallback onSearch;
  final List<Widget> filters;
  @override
  Widget build(BuildContext context) => Card(
      child: Padding(
          padding: const EdgeInsets.all(14),
          child: Wrap(spacing: 12, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
            SizedBox(
                width: 300,
                child: TextField(
                    controller: search,
                    onSubmitted: (_) => onSearch(),
                    decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search), labelText: 'ابحث بالاسم أو البريد أو الهاتف'))),
            FilledButton.icon(
                onPressed: onSearch, icon: const Icon(Icons.filter_alt_outlined), label: const Text('تصفية')),
            ...filters
          ])));
}

class _UserRow extends StatelessWidget {
  const _UserRow({required this.item, required this.onOpen, required this.onToggle});
  final AdminUserModel item;
  final VoidCallback onOpen, onToggle;
  @override
  Widget build(BuildContext context) => ListTile(
      onTap: onOpen,
      leading: CircleAvatar(
          backgroundColor: const Color(AppColors.surface),
          child: Text(item.name.isEmpty ? '?' : item.name.substring(0, 1),
              style: const TextStyle(color: Color(AppColors.darkBlue), fontWeight: FontWeight.w800))),
      title: Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text('${item.email} • ${item.role == 'vendor' ? 'تاجر' : 'عميل'}'),
      trailing: Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        _StatusChip(status: item.status),
        IconButton(
            onPressed: onToggle,
            tooltip: item.status == 'suspended' ? 'تفعيل' : 'إيقاف',
            icon: Icon(item.status == 'suspended' ? Icons.play_circle_outline : Icons.pause_circle_outline))
      ]));
}

class _VendorRow extends StatelessWidget {
  const _VendorRow({required this.item, required this.onOpen, required this.onAction});
  final AdminVendorModel item;
  final VoidCallback onOpen;
  final ValueChanged<String> onAction;
  @override
  Widget build(BuildContext context) => ListTile(
      onTap: onOpen,
      leading: CircleAvatar(
          backgroundColor: const Color(AppColors.surface),
          child: Icon(Icons.storefront_outlined, color: _statusColor(item.status))),
      title: Text(item.storeName, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text('${item.user?.name ?? 'بدون حساب'} • ${item.user?.email ?? ''}'),
      trailing: Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        _StatusChip(status: item.status),
        if (item.status == 'pending') ...[
          IconButton(
              onPressed: () => onAction('approve'),
              tooltip: 'اعتماد',
              icon: const Icon(Icons.check_circle_outline, color: Color(AppColors.success))),
          IconButton(
              onPressed: () => onAction('reject'),
              tooltip: 'رفض',
              icon: const Icon(Icons.cancel_outlined, color: Color(AppColors.error)))
        ],
        if (item.status == 'active')
          IconButton(
              onPressed: () => onAction('suspend'), tooltip: 'إيقاف', icon: const Icon(Icons.pause_circle_outline)),
        if (item.status == 'suspended')
          IconButton(
              onPressed: () => onAction('reactivate'),
              tooltip: 'إعادة تفعيل',
              icon: const Icon(Icons.play_circle_outline))
      ]));
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final String status;
  @override
  Widget build(BuildContext context) => Chip(
      label: Text(_statusLabel(status), style: TextStyle(fontSize: 11, color: _statusColor(status))),
      backgroundColor: _statusColor(status).withOpacity(.10),
      side: BorderSide.none);
}

class _Pagination extends StatelessWidget {
  const _Pagination({required this.meta, required this.onPage});
  final AdminPagination meta;
  final ValueChanged<int> onPage;
  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton(
            onPressed: meta.currentPage > 1 ? () => onPage(meta.currentPage - 1) : null,
            icon: const Icon(Icons.chevron_right)),
        Text('${meta.currentPage} / ${meta.lastPage}'),
        IconButton(
            onPressed: meta.currentPage < meta.lastPage ? () => onPage(meta.currentPage + 1) : null,
            icon: const Icon(Icons.chevron_left))
      ]);
}

class _UserDetails extends StatelessWidget {
  const _UserDetails({required this.user, required this.onClose});
  final AdminUserModel user;
  final VoidCallback onClose;
  @override
  Widget build(BuildContext context) => AlertDialog(
      title: Text(user.name),
      content: SizedBox(
          width: 430,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            _Detail('البريد', user.email),
            _Detail('الهاتف', user.phone),
            _Detail('الدور', user.role == 'vendor' ? 'تاجر' : 'عميل'),
            _Detail('الحالة', _statusLabel(user.status)),
            if (user.statusReason.isNotEmpty) _Detail('سبب الحالة', user.statusReason),
            _Detail('آخر دخول', _dateLabel(user.lastLoginAt))
          ])),
      actions: [TextButton(onPressed: onClose, child: const Text('إغلاق'))]);
}

class _VendorDetails extends StatelessWidget {
  const _VendorDetails({
    required this.vendor,
    required this.controller,
    required this.onClose,
  });

  final AdminVendorModel vendor;
  final AdminVendorsController controller;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text('ملف التوثيق التجاري (KYB): ${vendor.storeName}')),
          _StatusChip(status: vendor.status),
        ],
      ),
      content: SizedBox(
        width: 680,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Detail('حالة التوثيق (KYB)', '${vendor.onboardingStatus} (${vendor.completionPercentage}%)'),
              _Detail('الاسم القانوني', vendor.legalBusinessName),
              _Detail('نوع الكيان', vendor.businessType),
              _Detail('السجل التجاري / الوثيقة', vendor.commercialRegistrationNumber),
              _Detail('الرقم الضريبي', vendor.taxNumber),
              _Detail('المدينة', vendor.city),
              _Detail('المسؤول', '${vendor.user?.name ?? ''} • ${vendor.user?.email ?? ''} • ${vendor.user?.phone ?? ''}'),
              if (vendor.representative.isNotEmpty)
                _Detail(
                  'الممثل النظامي',
                  '${vendor.representative['full_name'] ?? ''} (${vendor.representative['job_title'] ?? ''}) — هوية: ${vendor.representative['national_id_or_iqama'] ?? ''}',
                ),
              _Detail('الكتالوج', 'منتجات: ${vendor.products} • خدمات: ${vendor.services}'),
              if (vendor.statusReason.isNotEmpty) _Detail('ملاحظات الحالة', vendor.statusReason),
              const Divider(height: 24),
              const Text('الوثائق الرسمية المرفوعة:', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              if (vendor.documents.isEmpty)
                const Text('لم يرفع التاجر وثائق بعد.')
              else
                for (final doc in vendor.documents)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('${doc['title'] ?? doc['document_type']} (${doc['verification_status']})'),
                    subtitle: Text(
                      '${doc['original_name'] ?? ''} ${doc['expiry_date'] != null ? "• تنتهي: ${doc['expiry_date']}" : ""}',
                    ),
                    trailing: Wrap(
                      spacing: 4,
                      children: [
                        IconButton(
                          tooltip: 'اعتماد الوثيقة',
                          onPressed: () => controller.reviewDocument(
                            vendor.id,
                            (doc['id'] as num).toInt(),
                            status: 'approved',
                          ),
                          icon: const Icon(Icons.check_circle_outline, color: Color(AppColors.success)),
                        ),
                        IconButton(
                          tooltip: 'طلب إعادة الرفع',
                          onPressed: () async {
                            final r = await _reasonDialog(context, 'سبب طلب إعادة رفع الوثيقة', required: true);
                            if (r == null) return;
                            await controller.reviewDocument(
                              vendor.id,
                              (doc['id'] as num).toInt(),
                              status: 'resubmission_required',
                              reason: r,
                            );
                          },
                          icon: const Icon(Icons.cancel_outlined, color: Color(AppColors.error)),
                        ),
                      ],
                    ),
                  ),
              const Divider(height: 24),
              const Text('الحساب البنكي للتسويات (IBAN):', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              if (vendor.bankAccounts.isEmpty)
                const Text('لم يُسجّل حساب بنكي بعد.')
              else
                for (final b in vendor.bankAccounts)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('${b['bank_name']} • ${b['iban_masked'] ?? ''}'),
                    subtitle: Text('المستفيد: ${b['beneficiary_name']} • الحالة: ${b['verification_status']}'),
                    trailing: Wrap(
                      spacing: 4,
                      children: [
                        IconButton(
                          tooltip: 'توثيق الحساب البنكي',
                          onPressed: () => controller.reviewBank(
                            vendor.id,
                            (b['id'] as num).toInt(),
                            status: 'verified',
                          ),
                          icon: const Icon(Icons.verified_outlined, color: Color(AppColors.success)),
                        ),
                        IconButton(
                          tooltip: 'رفض الحساب البنكي',
                          onPressed: () async {
                            final r = await _reasonDialog(context, 'سبب رفض الحساب البنكي', required: true);
                            if (r == null) return;
                            await controller.reviewBank(
                              vendor.id,
                              (b['id'] as num).toInt(),
                              status: 'rejected',
                              reason: r,
                            );
                          },
                          icon: const Icon(Icons.cancel_outlined, color: Color(AppColors.error)),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ),
      actions: [
        if (vendor.status == 'pending') ...[
          OutlinedButton(
            onPressed: () => controller.markUnderReview(vendor.id),
            child: const Text('تحويل لقيد الفحص'),
          ),
          OutlinedButton(
            onPressed: () async {
              final notes = await _reasonDialog(context, 'المعلومات / المستندات المطلوب استكمالها', required: true);
              if (notes == null) return;
              await controller.requestAdditionalInfo(vendor.id, notes);
            },
            child: const Text('طلب استكمال بيانات'),
          ),
          FilledButton(
            onPressed: () => controller.action(vendor.id, 'approve'),
            child: const Text('اعتماد وتفعيل المتجر'),
          ),
        ],
        TextButton(onPressed: onClose, child: const Text('إغلاق')),
      ],
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
            width: 100,
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, color: Color(AppColors.darkBlue)))),
        Expanded(child: Text(value.isEmpty ? 'غير متوفر' : value))
      ]));
}

class _Empty extends StatelessWidget {
  const _Empty({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.all(28),
      child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Color(AppColors.textSecondary))));
}

class _Error extends StatelessWidget {
  const _Error({required this.message, required this.retry});
  final String message;
  final VoidCallback retry;
  @override
  Widget build(BuildContext context) => Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(message),
        const SizedBox(height: 10),
        FilledButton(onPressed: retry, child: const Text('إعادة المحاولة'))
      ]));
}

Future<String?> _reasonDialog(BuildContext context, String title, {required bool required}) async {
  final text = TextEditingController();
  final result = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
              title: Text(title),
              content:
                  TextField(controller: text, maxLines: 4, decoration: const InputDecoration(labelText: 'اكتب السبب')),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
                FilledButton(
                    onPressed: () {
                      if (required && text.text.trim().length < 3) return;
                      Navigator.pop(context, text.text.trim());
                    },
                    child: const Text('تأكيد'))
              ]));
  text.dispose();
  return result;
}

String _statusLabel(String status) =>
    {'active': 'نشط', 'pending': 'قيد المراجعة', 'suspended': 'موقوف', 'rejected': 'مرفوض'}[status] ?? status;
Color _statusColor(String status) =>
    {
      'active': const Color(AppColors.success),
      'pending': const Color(AppColors.orange),
      'suspended': const Color(0xFF566573),
      'rejected': const Color(AppColors.error)
    }[status] ??
    const Color(AppColors.darkBlue);
String _dateLabel(DateTime? value) => value == null
    ? 'غير متوفر'
    : '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
