import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../controllers/admin_catalog_controllers.dart';
import '../models/admin_catalog_models.dart';

class ManageCategoriesScreen extends StatefulWidget {
  const ManageCategoriesScreen({super.key});
  @override
  State<ManageCategoriesScreen> createState() => _ManageCategoriesScreenState();
}

class _ManageCategoriesScreenState extends State<ManageCategoriesScreen> {
  late final AdminCategoriesController _controller;
  final _search = TextEditingController();
  @override
  void initState() {
    super.initState();
    _controller = AdminCategoriesController();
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
        if (_controller.state == AdminCatalogState.loading && data == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_controller.state == AdminCatalogState.error && data == null) {
          return _CatalogError(
              message: _controller.errorMessage ?? 'تعذر تحميل التصنيفات.', retry: () => _controller.load());
        }
        return _content(context, data!);
      });
  Widget _content(BuildContext context, AdminCategoriesPage data) => SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const _Title(title: 'إدارة التصنيفات', subtitle: 'تنظيم تصنيفات المنتجات والخدمات'),
        _Counters(items: [
          ('الإجمالي', data.stats.total),
          ('النشطة', data.stats.active),
          ('غير النشطة', data.stats.inactive)
        ]),
        const SizedBox(height: 18),
        _SearchFilter(
            search: _search,
            onSearch: () {
              _controller.search = _search.text;
              _controller.load();
            },
            status: _controller.status,
            onStatus: (value) {
              _controller.status = value;
              _controller.load();
            },
            statuses: const [('active', 'نشط'), ('inactive', 'غير نشط')],
            action: FilledButton.icon(
                onPressed: () => _edit(), icon: const Icon(Icons.add), label: const Text('إضافة تصنيف'))),
        const SizedBox(height: 18),
        Card(
            child: data.items.isEmpty
                ? const _Empty(text: 'لا توجد تصنيفات مطابقة.')
                : Column(
                    children: data.items
                        .map((item) => _CategoryRow(item: item, edit: () => _edit(item), remove: () => _remove(item)))
                        .toList())),
        _PageNav(meta: data.meta, onPage: (page) => _controller.load(page: page))
      ]));
  Future<void> _edit([AdminCategoryItem? item]) async {
    final result =
        await showDialog<Map<String, dynamic>>(context: context, builder: (_) => _CategoryDialog(item: item));
    if (result != null) await _controller.save(id: item?.id, body: result);
  }

  Future<void> _remove(AdminCategoryItem item) async {
    final ok = await _confirm(context, 'حذف التصنيف', 'هل تريد حذف ${item.name}؟');
    if (ok) await _controller.delete(item.id);
  }
}

class ManageProductsScreen extends StatefulWidget {
  const ManageProductsScreen({super.key});
  @override
  State<ManageProductsScreen> createState() => _ManageProductsScreenState();
}

class _ManageProductsScreenState extends State<ManageProductsScreen> {
  late final AdminProductsController _controller;
  final _search = TextEditingController();
  @override
  void initState() {
    super.initState();
    _controller = AdminProductsController();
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
        if (_controller.state == AdminCatalogState.loading && data == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_controller.state == AdminCatalogState.error && data == null) {
          return _CatalogError(
              message: _controller.errorMessage ?? 'تعذر تحميل المنتجات.', retry: () => _controller.load());
        }
        return _catalogContent(context, data!,
            title: 'إدارة المنتجات',
            subtitle: 'مراجعة واعتماد منتجات التجار',
            search: _search,
            status: _controller.status,
            onSearch: () {
              _controller.search = _search.text;
              _controller.load();
            },
            onStatus: (v) {
              _controller.status = v;
              _controller.load();
            },
            onOpen: _open,
            onAction: _action,
            onPage: (page) => _controller.load(page: page),
            actionLabel: 'منتج');
      });
  Future<void> _open(int id) async {
    await _controller.open(id);
    if (!mounted || _controller.selected == null) return;
    showDialog(
        context: context,
        builder: (_) => _CatalogDetails(item: _controller.selected!, onClose: () => Navigator.pop(context)));
  }

  Future<void> _action(int id, String action) async {
    String? reason;
    if (action == 'reject' || action == 'suspend') {
      reason = await _reason(context, action == 'reject' ? 'سبب رفض المنتج' : 'سبب إيقاف المنتج');
      if (reason == null) return;
    }
    await _controller.action(id, action, reason: reason);
  }
}

class ManageServicesScreen extends StatefulWidget {
  const ManageServicesScreen({super.key});
  @override
  State<ManageServicesScreen> createState() => _ManageServicesScreenState();
}

class _ManageServicesScreenState extends State<ManageServicesScreen> {
  late final AdminServicesController _controller;
  final _search = TextEditingController();
  @override
  void initState() {
    super.initState();
    _controller = AdminServicesController();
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
        if (_controller.state == AdminCatalogState.loading && data == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_controller.state == AdminCatalogState.error && data == null) {
          return _CatalogError(
              message: _controller.errorMessage ?? 'تعذر تحميل الخدمات.', retry: () => _controller.load());
        }
        return _catalogContent(context, data!,
            title: 'إدارة الخدمات',
            subtitle: 'مراجعة واعتماد خدمات التجار',
            search: _search,
            status: _controller.status,
            onSearch: () {
              _controller.search = _search.text;
              _controller.load();
            },
            onStatus: (v) {
              _controller.status = v;
              _controller.load();
            },
            onOpen: _open,
            onAction: _action,
            onPage: (page) => _controller.load(page: page),
            actionLabel: 'خدمة');
      });
  Future<void> _open(int id) async {
    await _controller.open(id);
    if (!mounted || _controller.selected == null) return;
    showDialog(
        context: context,
        builder: (_) => _CatalogDetails(item: _controller.selected!, onClose: () => Navigator.pop(context)));
  }

  Future<void> _action(int id, String action) async {
    String? reason;
    if (action == 'reject' || action == 'suspend') {
      reason = await _reason(context, action == 'reject' ? 'سبب رفض الخدمة' : 'سبب إيقاف الخدمة');
      if (reason == null) return;
    }
    await _controller.action(id, action, reason: reason);
  }
}

Widget _catalogContent(BuildContext context, AdminCatalogPage data,
    {required String title,
    required String subtitle,
    required TextEditingController search,
    required String? status,
    required VoidCallback onSearch,
    required ValueChanged<String?> onStatus,
    required ValueChanged<int> onOpen,
    required void Function(int, String) onAction,
    required ValueChanged<int> onPage,
    required String actionLabel}) {
  return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Title(title: title, subtitle: subtitle),
        _Counters(items: [
          ('الإجمالي', data.stats.total),
          ('قيد المراجعة', data.stats.pending),
          ('المعتمدة', data.stats.approved),
          ('المرفوضة', data.stats.rejected),
          ('الموقوفة', data.stats.suspended)
        ]),
        const SizedBox(height: 18),
        _SearchFilter(search: search, onSearch: onSearch, status: status, onStatus: onStatus, statuses: const [
          ('pending', 'قيد المراجعة'),
          ('approved', 'معتمد'),
          ('rejected', 'مرفوض'),
          ('suspended', 'موقوف')
        ]),
        const SizedBox(height: 18),
        Card(
            child: data.items.isEmpty
                ? _Empty(text: 'لا توجد $actionLabel مطابقة.')
                : Column(
                    children: data.items
                        .map((item) => _CatalogRow(
                            item: item, onOpen: () => onOpen(item.id), onAction: (action) => onAction(item.id, action)))
                        .toList())),
        _PageNav(meta: data.meta, onPage: onPage)
      ]));
}

class _Title extends StatelessWidget {
  const _Title({required this.title, required this.subtitle});
  final String title, subtitle;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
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

class _Counters extends StatelessWidget {
  const _Counters({required this.items});
  final List<(String, int)> items;
  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: items.map((item) {
        return SizedBox(
          width: 150,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.$1, style: const TextStyle(fontSize: 12, color: Color(AppColors.textSecondary))),
                  const SizedBox(height: 5),
                  Text('${item.$2}',
                      style:
                          const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: Color(AppColors.darkBlue))),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _SearchFilter extends StatelessWidget {
  const _SearchFilter(
      {required this.search,
      required this.onSearch,
      required this.status,
      required this.onStatus,
      required this.statuses,
      this.action});
  final TextEditingController search;
  final VoidCallback onSearch;
  final String? status;
  final ValueChanged<String?> onStatus;
  final List<(String, String)> statuses;
  final Widget? action;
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
                    decoration:
                        const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'ابحث عن اسم أو تاجر'))),
            FilledButton.icon(
                onPressed: onSearch, icon: const Icon(Icons.filter_alt_outlined), label: const Text('تصفية')),
            DropdownButton<String?>(
                value: status,
                hint: const Text('كل الحالات'),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('كل الحالات')),
                  ...statuses.map((item) => DropdownMenuItem<String?>(value: item.$1, child: Text(item.$2)))
                ],
                onChanged: onStatus),
            if (action != null) action!
          ])));
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.item, required this.edit, required this.remove});
  final AdminCategoryItem item;
  final VoidCallback edit, remove;
  @override
  Widget build(BuildContext context) => ListTile(
      leading: const CircleAvatar(
          backgroundColor: Color(AppColors.surface),
          child: Icon(Icons.category_outlined, color: Color(AppColors.darkBlue))),
      title: Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text('${item.productsCount} منتج • ${item.servicesCount} خدمة'),
      trailing: Wrap(children: [
        _StatusChip(status: item.status),
        IconButton(onPressed: edit, icon: const Icon(Icons.edit_outlined)),
        IconButton(onPressed: remove, icon: const Icon(Icons.delete_outline, color: Color(AppColors.error)))
      ]));
}

class _CatalogRow extends StatelessWidget {
  const _CatalogRow({required this.item, required this.onOpen, required this.onAction});
  final AdminCatalogItem item;
  final VoidCallback onOpen;
  final ValueChanged<String> onAction;
  @override
  Widget build(BuildContext context) => ListTile(
      onTap: onOpen,
      leading: CircleAvatar(
          backgroundColor: const Color(AppColors.surface),
          child: Icon(Icons.inventory_2_outlined, color: _statusColor(item.status))),
      title: Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(
          '${item.vendorName.isEmpty ? 'بدون تاجر' : item.vendorName} • ${item.price.toStringAsFixed(2)} ${item.currency}'),
      trailing: Wrap(spacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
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
        if (item.status == 'approved')
          IconButton(
              onPressed: () => onAction('suspend'), tooltip: 'إيقاف', icon: const Icon(Icons.pause_circle_outline)),
        if (item.status == 'suspended')
          IconButton(
              onPressed: () => onAction('reactivate'),
              tooltip: 'إعادة تفعيل',
              icon: const Icon(Icons.play_circle_outline))
      ]));
}

class _CatalogDetails extends StatelessWidget {
  const _CatalogDetails({required this.item, required this.onClose});
  final AdminCatalogItem item;
  final VoidCallback onClose;
  @override
  Widget build(BuildContext context) => AlertDialog(
      title: Text(item.name),
      content: SizedBox(
          width: 480,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            _Detail('التاجر', item.vendorName),
            _Detail('التصنيف', item.categoryName),
            _Detail('السعر', '${item.price.toStringAsFixed(2)} ${item.currency}'),
            _Detail('التقييم', '${item.rating} (${item.reviewsCount})'),
            _Detail('الحالة', _statusLabel(item.status)),
            _Detail('الوصف', item.description),
            if (item.statusReason.isNotEmpty) _Detail('سبب الحالة', item.statusReason)
          ])),
      actions: [TextButton(onPressed: onClose, child: const Text('إغلاق'))]);
}

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog({this.item});
  final AdminCategoryItem? item;
  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  late final TextEditingController name, icon, description, order;
  @override
  void initState() {
    super.initState();
    final i = widget.item;
    name = TextEditingController(text: i?.name ?? '');
    icon = TextEditingController(text: i?.icon ?? 'category');
    description = TextEditingController(text: i?.description ?? '');
    order = TextEditingController(text: '${i?.sortOrder ?? 0}');
  }

  @override
  void dispose() {
    name.dispose();
    icon.dispose();
    description.dispose();
    order.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
          title: Text(widget.item == null ? 'إضافة تصنيف' : 'تعديل التصنيف'),
          content: SizedBox(
              width: 420,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم التصنيف')),
                TextField(controller: icon, decoration: const InputDecoration(labelText: 'الأيقونة')),
                TextField(controller: description, maxLines: 3, decoration: const InputDecoration(labelText: 'الوصف')),
                TextField(
                    controller: order,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'ترتيب العرض'))
              ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            FilledButton(
                onPressed: () {
                  if (name.text.trim().isEmpty) return;
                  Navigator.pop(context, {
                    'name': name.text.trim(),
                    'icon': icon.text.trim(),
                    'description': description.text.trim(),
                    'sort_order': int.tryParse(order.text) ?? 0
                  });
                },
                child: const Text('حفظ'))
          ]);
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final String status;
  @override
  Widget build(BuildContext context) => Chip(
      label: Text(_statusLabel(status), style: TextStyle(fontSize: 11, color: _statusColor(status))),
      backgroundColor: _statusColor(status).withOpacity(0.10),
      side: BorderSide.none);
}

class _PageNav extends StatelessWidget {
  const _PageNav({required this.meta, required this.onPage});
  final AdminCatalogPagination meta;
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

class _Detail extends StatelessWidget {
  const _Detail(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
            width: 90,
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

class _CatalogError extends StatelessWidget {
  const _CatalogError({required this.message, required this.retry});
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

Future<String?> _reason(BuildContext context, String title) async {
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
                      if (text.text.trim().length < 3) return;
                      Navigator.pop(context, text.text.trim());
                    },
                    child: const Text('تأكيد'))
              ]));
  text.dispose();
  return result;
}

Future<bool> _confirm(BuildContext context, String title, String message) async =>
    await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(title: Text(title), content: Text(message), actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('تأكيد'))
            ])) ??
    false;
String _statusLabel(String status) =>
    {
      'active': 'نشط',
      'inactive': 'غير نشط',
      'pending': 'قيد المراجعة',
      'approved': 'معتمد',
      'rejected': 'مرفوض',
      'suspended': 'موقوف'
    }[status] ??
    status;
Color _statusColor(String status) =>
    {
      'active': const Color(AppColors.success),
      'inactive': const Color(0xFF566573),
      'pending': const Color(AppColors.orange),
      'approved': const Color(AppColors.success),
      'rejected': const Color(AppColors.error),
      'suspended': const Color(0xFF566573)
    }[status] ??
    const Color(AppColors.darkBlue);
