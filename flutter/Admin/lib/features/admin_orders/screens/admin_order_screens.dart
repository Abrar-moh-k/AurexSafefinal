import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../controllers/admin_order_controllers.dart';
import '../models/admin_order_models.dart';

class ManageOrdersScreen extends StatefulWidget {
  const ManageOrdersScreen({super.key});
  @override
  State<ManageOrdersScreen> createState() => _ManageOrdersScreenState();
}

class _ManageOrdersScreenState extends State<ManageOrdersScreen> {
  late final AdminOrdersController _controller;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller = AdminOrdersController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load());
  }

  @override
  void dispose() {
    _search.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        final data = _controller.pageData;
        if (_controller.state == AdminOrderState.loading && data == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_controller.state == AdminOrderState.error && data == null) {
          return _ErrorView(
              message: _controller.errorMessage ?? 'تعذر تحميل الطلبات.', retry: () => _controller.load());
        }
        return _ordersContent(context, data!, _controller);
      },
    );
  }

  Widget _ordersContent(BuildContext context, AdminOrdersPage data, AdminOrdersController controller) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _PageTitle(title: 'طلبات المنتجات', subtitle: 'متابعة دورة الطلب من المراجعة حتى التسليم'),
          _StatsRow(items: [
            ('الإجمالي', data.stats.total),
            ('قيد المراجعة', data.stats.pending),
            ('قيد التجهيز', data.stats.processing),
            ('تم الشحن', data.stats.shipped),
            ('مكتمل', data.stats.delivered)
          ]),
          const SizedBox(height: 18),
          _FilterBar(
              search: _search,
              status: controller.status,
              onSearch: () {
                controller.search = _search.text;
                controller.load();
              },
              onStatus: (value) {
                controller.status = value;
                controller.load();
              },
              statuses: const [
                ('pending', 'قيد المراجعة'),
                ('accepted', 'مقبول'),
                ('processing', 'قيد التجهيز'),
                ('shipped', 'تم الشحن'),
                ('delivered', 'تم التسليم'),
                ('cancelled', 'ملغي')
              ]),
          const SizedBox(height: 18),
          Card(
              child: data.items.isEmpty
                  ? const _EmptyView(text: 'لا توجد طلبات منتجات مطابقة.')
                  : Column(
                      children: data.items
                          .map((item) => _OrderRow(
                              item: item, onOpen: () => _open(item.id), onAction: (status) => _action(item.id, status)))
                          .toList())),
          _Pagination(meta: data.meta, onPage: (page) => controller.load(page: page)),
        ],
      ),
    );
  }

  Future<void> _open(int id) async {
    await _controller.open(id);
    if (!mounted || _controller.selected == null) return;
    showDialog(
        context: context,
        builder: (_) => _OrderDetails(item: _controller.selected!, onClose: () => Navigator.pop(context)));
  }

  Future<void> _action(int id, String status) async {
    String? reason;
    if (status == 'cancelled') {
      reason = await _reason('سبب إلغاء الطلب');
      if (reason == null) return;
    }
    await _controller.updateStatus(id, status, reason: reason);
    if (mounted && _controller.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_controller.errorMessage!)));
    }
  }

  Future<String?> _reason(String title) async {
    final field = TextEditingController();
    final value = await showDialog<String>(
        context: context,
        builder: (_) => Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
                title: Text(title),
                content: TextField(
                    controller: field,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'السبب', border: OutlineInputBorder())),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
                  FilledButton(
                      onPressed: () {
                        if (field.text.trim().length < 3) return;
                        Navigator.pop(context, field.text.trim());
                      },
                      child: const Text('تأكيد'))
                ])));
    field.dispose();
    return value;
  }
}

class ManageServiceRequestsScreen extends StatefulWidget {
  const ManageServiceRequestsScreen({super.key});
  @override
  State<ManageServiceRequestsScreen> createState() => _ManageServiceRequestsScreenState();
}

class _ManageServiceRequestsScreenState extends State<ManageServiceRequestsScreen> {
  late final AdminServiceRequestsController _controller;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller = AdminServiceRequestsController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load());
  }

  @override
  void dispose() {
    _search.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        final data = _controller.pageData;
        if (_controller.state == AdminOrderState.loading && data == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_controller.state == AdminOrderState.error && data == null) {
          return _ErrorView(
              message: _controller.errorMessage ?? 'تعذر تحميل طلبات الخدمات.', retry: () => _controller.load());
        }
        return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const _PageTitle(title: 'طلبات الخدمات', subtitle: 'متابعة طلبات الخدمات والجدولة والتنفيذ'),
              _StatsRow(items: [
                ('الإجمالي', data!.stats.total),
                ('قيد المراجعة', data.stats.pending),
                ('مقبول', data.stats.accepted),
                ('قيد التنفيذ', data.stats.inProgress),
                ('مكتمل', data.stats.completed)
              ]),
              const SizedBox(height: 18),
              _FilterBar(
                  search: _search,
                  status: _controller.status,
                  onSearch: () {
                    _controller.search = _search.text;
                    _controller.load();
                  },
                  onStatus: (value) {
                    _controller.status = value;
                    _controller.load();
                  },
                  statuses: const [
                    ('pending', 'قيد المراجعة'),
                    ('accepted', 'مقبول'),
                    ('in_progress', 'قيد التنفيذ'),
                    ('awaiting_confirmation', 'بانتظار التأكيد'),
                    ('completed', 'مكتمل'),
                    ('cancelled', 'ملغي')
                  ]),
              const SizedBox(height: 18),
              Card(
                  child: data.items.isEmpty
                      ? const _EmptyView(text: 'لا توجد طلبات خدمات مطابقة.')
                      : Column(
                          children: data.items
                              .map((item) => _ServiceRequestRow(
                                  item: item,
                                  onOpen: () => _open(item.id),
                                  onAction: (status) => _action(item.id, status)))
                              .toList())),
              _Pagination(meta: data.meta, onPage: (page) => _controller.load(page: page))
            ]));
      },
    );
  }

  Future<void> _open(int id) async {
    await _controller.open(id);
    if (!mounted || _controller.selected == null) return;
    showDialog(
        context: context,
        builder: (_) => _ServiceRequestDetails(item: _controller.selected!, onClose: () => Navigator.pop(context)));
  }

  Future<void> _action(int id, String status) async {
    String? reason;
    if (status == 'cancelled') {
      reason = await _reason('سبب إلغاء طلب الخدمة');
      if (reason == null) return;
    }
    await _controller.updateStatus(id, status, reason: reason);
    if (mounted && _controller.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_controller.errorMessage!)));
    }
  }

  Future<String?> _reason(String title) async {
    final field = TextEditingController();
    final value = await showDialog<String>(
        context: context,
        builder: (_) => Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
                title: Text(title),
                content: TextField(
                    controller: field,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'السبب', border: OutlineInputBorder())),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
                  FilledButton(
                      onPressed: () {
                        if (field.text.trim().length < 3) return;
                        Navigator.pop(context, field.text.trim());
                      },
                      child: const Text('تأكيد'))
                ])));
    field.dispose();
    return value;
  }
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({required this.item, required this.onOpen, required this.onAction});
  final AdminOrder item;
  final VoidCallback onOpen;
  final ValueChanged<String> onAction;
  @override
  Widget build(BuildContext context) {
    return ListTile(
        onTap: onOpen,
        leading: CircleAvatar(
            backgroundColor: const Color(AppColors.surface),
            child: Icon(Icons.shopping_bag_outlined, color: _statusColor(item.status))),
        title: Text(item.orderNumber, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text('${item.customerName} • ${item.itemCount} عناصر • ${item.total.toStringAsFixed(2)} ر.س'),
        trailing: Wrap(
            spacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [_StatusChip(status: item.status, label: item.statusLabel), ..._orderActions(item.status)]));
  }

  List<Widget> _orderActions(String status) {
    final actions = <Widget>[];
    if (status == 'pending') {
      actions.add(_actionButton('accepted', Icons.check_circle_outline, 'قبول', const Color(AppColors.success)));
    }
    if (status == 'accepted') {
      actions.add(_actionButton('processing', Icons.inventory_2_outlined, 'تجهيز', const Color(AppColors.darkBlue)));
    }
    if (status == 'processing') {
      actions.add(_actionButton('shipped', Icons.local_shipping_outlined, 'شحن', const Color(AppColors.darkBlue)));
    }
    if (status == 'shipped') {
      actions.add(_actionButton('delivered', Icons.done_all, 'تسليم', const Color(AppColors.success)));
    }
    if (status == 'pending' || status == 'accepted' || status == 'processing') {
      actions.add(_actionButton('cancelled', Icons.cancel_outlined, 'إلغاء', const Color(AppColors.error)));
    }
    return actions;
  }

  Widget _actionButton(String status, IconData icon, String tooltip, Color color) => Tooltip(
        message: tooltip,
        child: OutlinedButton.icon(
          onPressed: () => onAction(status),
          icon: Icon(icon, color: color, size: 18),
          label: Text(tooltip),
          style: OutlinedButton.styleFrom(
            foregroundColor: color,
            minimumSize: const Size(44, 44),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            side: BorderSide(color: color.withOpacity(0.55)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ),
      );
}

class _ServiceRequestRow extends StatelessWidget {
  const _ServiceRequestRow({required this.item, required this.onOpen, required this.onAction});
  final AdminServiceRequest item;
  final VoidCallback onOpen;
  final ValueChanged<String> onAction;
  @override
  Widget build(BuildContext context) {
    return ListTile(
        onTap: onOpen,
        leading: CircleAvatar(
            backgroundColor: const Color(AppColors.surface),
            child: Icon(Icons.handyman_outlined, color: _statusColor(item.status))),
        title: Text(item.requestNumber, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text('${item.serviceName} • ${item.customerName} • ${item.vendorName}'),
        trailing: Wrap(
            spacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [_StatusChip(status: item.status, label: item.statusLabel), ..._actions(item.status)]));
  }

  List<Widget> _actions(String status) {
    final actions = <Widget>[];
    if (status == 'pending') {
      actions.add(_button('accepted', Icons.check_circle_outline, 'قبول', const Color(AppColors.success)));
    }
    if (status == 'accepted') {
      actions.add(_button('in_progress', Icons.engineering_outlined, 'بدء التنفيذ', const Color(AppColors.darkBlue)));
    }
    if (status == 'in_progress') {
      actions.add(_button(
          'awaiting_confirmation', Icons.hourglass_top_outlined, 'بانتظار التأكيد', const Color(AppColors.orange)));
    }
    if (status == 'awaiting_confirmation') {
      actions.add(_button('completed', Icons.done_all, 'إكمال', const Color(AppColors.success)));
    }
    if (status == 'pending' || status == 'accepted' || status == 'in_progress') {
      actions.add(_button('cancelled', Icons.cancel_outlined, 'إلغاء', const Color(AppColors.error)));
    }
    return actions;
  }

  Widget _button(String status, IconData icon, String tooltip, Color color) => Tooltip(
        message: tooltip,
        child: OutlinedButton.icon(
          onPressed: () => onAction(status),
          icon: Icon(icon, color: color, size: 18),
          label: Text(tooltip),
          style: OutlinedButton.styleFrom(
            foregroundColor: color,
            minimumSize: const Size(44, 44),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            side: BorderSide(color: color.withOpacity(0.55)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ),
      );
}

class _OrderDetails extends StatelessWidget {
  const _OrderDetails({required this.item, required this.onClose});
  final AdminOrder item;
  final VoidCallback onClose;
  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: Text('تفاصيل الطلب ${item.orderNumber}'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _DetailLine('العميل', item.customerName),
                _DetailLine('الهاتف', item.customerPhone),
                _DetailLine('الحالة', item.statusLabel),
                _DetailLine('الدفع', item.paymentStatusLabel),
                _DetailLine('الإجمالي', '${item.total.toStringAsFixed(2)} ر.س'),
                const Divider(),
                const Text('العناصر', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                ...item.items.map((line) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(children: [
                        Expanded(child: Text(line.productName)),
                        Text('${line.quantity} × ${line.unitPrice.toStringAsFixed(2)}')
                      ]),
                    )),
              ],
            ),
          ),
        ),
        actions: [TextButton(onPressed: onClose, child: const Text('إغلاق'))],
      ),
    );
  }
}

class _ServiceRequestDetails extends StatelessWidget {
  const _ServiceRequestDetails({required this.item, required this.onClose});
  final AdminServiceRequest item;
  final VoidCallback onClose;
  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: Text('تفاصيل الطلب ${item.requestNumber}'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _DetailLine('الخدمة', item.serviceName),
                _DetailLine('العميل', item.customerName),
                _DetailLine('الهاتف', item.customerPhone),
                _DetailLine('التاجر', item.vendorName),
                _DetailLine('الحالة', item.statusLabel),
                _DetailLine('التاريخ المجدول', _dateLabel(item.scheduledDate)),
                const Divider(),
                const Text('تفاصيل الطلب', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(item.requestDetails.isEmpty ? 'لا توجد تفاصيل إضافية.' : item.requestDetails),
              ],
            ),
          ),
        ),
        actions: [TextButton(onPressed: onClose, child: const Text('إغلاق'))],
      ),
    );
  }
}

class _PageTitle extends StatelessWidget {
  const _PageTitle({required this.title, required this.subtitle});
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Color(AppColors.darkBlue))),
        const SizedBox(height: 4),
        Text(subtitle, style: const TextStyle(color: Color(AppColors.textSecondary)))
      ]));
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.items});
  final List<(String, int)> items;
  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: items
          .map((item) => SizedBox(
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
                            style: const TextStyle(
                                fontSize: 23, fontWeight: FontWeight.w800, color: Color(AppColors.darkBlue))),
                      ],
                    ),
                  ),
                ),
              ))
          .toList(),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar(
      {required this.search,
      required this.status,
      required this.onSearch,
      required this.onStatus,
      required this.statuses});
  final TextEditingController search;
  final String? status;
  final VoidCallback onSearch;
  final ValueChanged<String?> onStatus;
  final List<(String, String)> statuses;
  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Wrap(
          spacing: 12,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
                width: 300,
                child: TextField(
                    controller: search,
                    onSubmitted: (_) => onSearch(),
                    decoration:
                        const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'ابحث برقم الطلب أو الاسم'))),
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
          ],
        ),
      ),
    );
  }
}

class _Pagination extends StatelessWidget {
  const _Pagination({required this.meta, required this.onPage});
  final dynamic meta;
  final ValueChanged<int> onPage;
  @override
  Widget build(BuildContext context) {
    final page = meta.currentPage as int;
    final last = meta.lastPage as int;
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(onPressed: page > 1 ? () => onPage(page - 1) : null, icon: const Icon(Icons.chevron_right)),
          Text('صفحة $page من $last'),
          IconButton(onPressed: page < last ? () => onPage(page + 1) : null, icon: const Icon(Icons.chevron_left))
        ]));
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status, required this.label});
  final String status, label;
  @override
  Widget build(BuildContext context) => Chip(
      label: Text(label, style: TextStyle(fontSize: 11, color: _statusColor(status), fontWeight: FontWeight.w700)),
      backgroundColor: _statusColor(status).withOpacity(.10),
      side: BorderSide.none,
      visualDensity: VisualDensity.compact);
}

class _DetailLine extends StatelessWidget {
  const _DetailLine(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 125, child: Text('$label:', style: const TextStyle(fontWeight: FontWeight.w700))),
        Expanded(child: Text(value.isEmpty ? 'غير متوفر' : value))
      ]));
}

class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.all(40),
      child: Center(child: Text(text, style: const TextStyle(color: Color(AppColors.textSecondary)))));
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.retry});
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

Color _statusColor(String status) => switch (status) {
      'delivered' || 'completed' => const Color(AppColors.success),
      'cancelled' => const Color(AppColors.error),
      'processing' || 'in_progress' || 'shipped' => const Color(AppColors.orange),
      'accepted' || 'awaiting_confirmation' => const Color(AppColors.darkBlue),
      _ => const Color(0xFF7F8C8D)
    };
String _dateLabel(DateTime? value) => value == null
    ? 'غير محدد'
    : '${value.year}/${value.month.toString().padLeft(2, '0')}/${value.day.toString().padLeft(2, '0')}';
