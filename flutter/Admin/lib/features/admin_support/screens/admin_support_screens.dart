import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../controllers/admin_support_controllers.dart';
import '../models/admin_support_models.dart';

class ManageComplaintsScreen extends StatefulWidget {
  const ManageComplaintsScreen({super.key});
  @override
  State<ManageComplaintsScreen> createState() => _ManageComplaintsScreenState();
}

class _ManageComplaintsScreenState extends State<ManageComplaintsScreen> {
  late final AdminComplaintsController _controller;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller = AdminComplaintsController();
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
        if (_controller.state == AdminSupportState.loading && data == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_controller.state == AdminSupportState.error && data == null) {
          return _SupportError(
              message: _controller.errorMessage ?? 'تعذر تحميل الشكاوى.', retry: () => _controller.load());
        }
        return _content(context, data!);
      },
    );
  }

  Widget _content(BuildContext context, AdminComplaintsPage data) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SupportTitle(title: 'إدارة الشكاوى', subtitle: 'مراجعة شكاوى العملاء ومعالجة القرار والحل'),
          _SupportStats(items: [
            ('الإجمالي', data.stats.total),
            ('قيد الانتظار', data.stats.pending),
            ('قيد المراجعة', data.stats.underReview),
            ('تم الحل', data.stats.resolved),
            ('مرفوضة', data.stats.rejected)
          ]),
          const SizedBox(height: 18),
          _ComplaintFilters(
              search: _search,
              status: _controller.status,
              complaintType: _controller.complaintType,
              onSearch: () {
                _controller.search = _search.text;
                _controller.load();
              },
              onStatus: (value) {
                _controller.status = value;
                _controller.load();
              },
              onType: (value) {
                _controller.complaintType = value;
                _controller.load();
              }),
          const SizedBox(height: 18),
          Card(
              child: data.items.isEmpty
                  ? const _SupportEmpty(text: 'لا توجد شكاوى مطابقة.')
                  : Column(
                      children: data.items
                          .map((item) => _ComplaintRow(
                              item: item, onOpen: () => _open(item.id), onAction: (status) => _action(item.id, status)))
                          .toList())),
          _SupportPagination(meta: data.meta, onPage: (page) => _controller.load(page: page)),
        ],
      ),
    );
  }

  Future<void> _open(int id) async {
    await _controller.open(id);
    if (!mounted || _controller.selected == null) return;
    showDialog(
        context: context,
        builder: (_) => _ComplaintDetails(item: _controller.selected!, onClose: () => Navigator.pop(context)));
  }

  Future<void> _action(int id, String status) async {
    String? resolution;
    if (status == 'resolved' || status == 'rejected') {
      resolution = await _resolution(status == 'resolved' ? 'الحل أو الإجراء المتخذ' : 'سبب رفض الشكوى');
      if (resolution == null) return;
    }
    await _controller.updateStatus(id, status, resolution: resolution);
    if (mounted && _controller.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_controller.errorMessage!)));
    }
  }

  Future<String?> _resolution(String label) async {
    final field = TextEditingController();
    final value = await showDialog<String>(
        context: context,
        builder: (_) => Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
                title: Text(label),
                content: TextField(
                    controller: field,
                    maxLines: 4,
                    decoration: const InputDecoration(labelText: 'التفاصيل', border: OutlineInputBorder())),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
                  FilledButton(
                      onPressed: () {
                        if (field.text.trim().length < 3) return;
                        Navigator.pop(context, field.text.trim());
                      },
                      child: const Text('حفظ'))
                ])));
    field.dispose();
    return value;
  }
}

class ManageChatScreen extends StatefulWidget {
  const ManageChatScreen({super.key});
  @override
  State<ManageChatScreen> createState() => _ManageChatScreenState();
}

class _ManageChatScreenState extends State<ManageChatScreen> {
  late final AdminChatController _controller;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller = AdminChatController();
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
        if (_controller.state == AdminSupportState.loading && data == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_controller.state == AdminSupportState.error && data == null) {
          return _SupportError(
              message: _controller.errorMessage ?? 'تعذر تحميل المحادثات.', retry: () => _controller.load());
        }
        return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const _SupportTitle(
                  title: 'مراقبة المحادثات', subtitle: 'عرض محادثات العملاء والتجار للمتابعة والدعم — قراءة فقط'),
              _SupportStats(items: [
                ('المحادثات', data!.stats.total),
                ('غير المقروءة', data.stats.unreadThreads),
                ('الرسائل', data.stats.messages),
                ('رسائل اليوم', data.stats.messagesToday)
              ]),
              const SizedBox(height: 18),
              _ChatFilters(
                  search: _search,
                  unreadOnly: _controller.unreadOnly,
                  onSearch: () {
                    _controller.search = _search.text;
                    _controller.load();
                  },
                  onUnread: (value) {
                    _controller.unreadOnly = value;
                    _controller.load();
                  }),
              const SizedBox(height: 18),
              Card(
                  child: data.items.isEmpty
                      ? const _SupportEmpty(text: 'لا توجد محادثات مطابقة.')
                      : Column(
                          children:
                              data.items.map((item) => _ChatRow(item: item, onOpen: () => _open(item.id))).toList())),
              _SupportPagination(meta: data.meta, onPage: (page) => _controller.load(page: page))
            ]));
      },
    );
  }

  Future<void> _open(int id) async {
    await _controller.open(id);
    if (!mounted || _controller.selected == null) return;
    showDialog(
        context: context,
        builder: (_) => _ChatDetails(item: _controller.selected!, onClose: () => Navigator.pop(context)));
  }
}

class _ComplaintRow extends StatelessWidget {
  const _ComplaintRow({required this.item, required this.onOpen, required this.onAction});
  final AdminComplaint item;
  final VoidCallback onOpen;
  final ValueChanged<String> onAction;
  @override
  Widget build(BuildContext context) => ListTile(
      onTap: onOpen,
      leading: CircleAvatar(
          backgroundColor: const Color(AppColors.surface),
          child: Icon(Icons.report_problem_outlined, color: _supportStatusColor(item.status))),
      title: Text('${item.ticketNumber} — ${item.title}', style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text('${item.customerName} • ${item.complaintTypeLabel} • ${item.vendorName}'),
      trailing: Wrap(
          spacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [_SupportChip(status: item.status, label: item.statusLabel), ..._actions(item.status)]));
  List<Widget> _actions(String status) {
    final items = <Widget>[];
    if (status == 'pending') {
      items.add(_button('under_review', Icons.visibility_outlined, 'بدء المراجعة', const Color(AppColors.darkBlue)));
    }
    if (status == 'under_review') {
      items.add(_button('resolved', Icons.check_circle_outline, 'حل الشكوى', const Color(AppColors.success)));
      items.add(_button('rejected', Icons.cancel_outlined, 'رفض الشكوى', const Color(AppColors.error)));
    }
    return items;
  }

  Widget _button(String status, IconData icon, String tooltip, Color color) =>
      IconButton(onPressed: () => onAction(status), tooltip: tooltip, icon: Icon(icon, color: color));
}

class _ChatRow extends StatelessWidget {
  const _ChatRow({required this.item, required this.onOpen});
  final AdminChatThread item;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) => ListTile(
      onTap: onOpen,
      leading: CircleAvatar(
          backgroundColor: const Color(AppColors.surface),
          child: Icon(Icons.chat_bubble_outline,
              color: item.unreadCount > 0 ? const Color(AppColors.orange) : const Color(AppColors.darkBlue))),
      title: Text('${item.customerName} ↔ ${item.vendorName}', style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text('${item.lastPreview.isEmpty ? 'لا توجد رسائل' : item.lastPreview} • ${item.messageCount} رسالة'),
      trailing: Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        if (item.unreadCount > 0)
          CircleAvatar(
              radius: 12,
              backgroundColor: const Color(AppColors.orange),
              child: Text('${item.unreadCount}', style: const TextStyle(color: Colors.white, fontSize: 11))),
        const Icon(Icons.chevron_left)
      ]));
}

class _ComplaintDetails extends StatelessWidget {
  const _ComplaintDetails({required this.item, required this.onClose});
  final AdminComplaint item;
  final VoidCallback onClose;
  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: Text('الشكوى ${item.ticketNumber}'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SupportDetail('العنوان', item.title),
                _SupportDetail('النوع', item.complaintTypeLabel),
                _SupportDetail('الحالة', item.statusLabel),
                _SupportDetail('العميل', item.customerName),
                _SupportDetail('التاجر', item.vendorName),
                _SupportDetail('الطلب', item.orderNumber.isEmpty ? item.serviceRequestNumber : item.orderNumber),
                const Divider(),
                const Text('الوصف', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(item.description),
                if (item.resolution.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text('الحل أو القرار', style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(item.resolution),
                ],
              ],
            ),
          ),
        ),
        actions: [TextButton(onPressed: onClose, child: const Text('إغلاق'))],
      ),
    );
  }
}

class _ChatDetails extends StatelessWidget {
  const _ChatDetails({required this.item, required this.onClose});
  final AdminChatThread item;
  final VoidCallback onClose;
  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: Text('محادثة ${item.customerName} مع ${item.vendorName}'),
        content: SizedBox(
          width: 650,
          height: 500,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('هذه المحادثة للمتابعة الإدارية فقط ولا يمكن تعديلها من هنا.',
                  style: TextStyle(color: Colors.orange.shade800, fontSize: 12)),
              const SizedBox(height: 10),
              Expanded(
                child: item.messages.isEmpty
                    ? const _SupportEmpty(text: 'لا توجد رسائل.')
                    : ListView.separated(
                        itemCount: item.messages.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, index) => _MessageBubble(message: item.messages[index])),
              ),
            ],
          ),
        ),
        actions: [TextButton(onPressed: onClose, child: const Text('إغلاق'))],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});
  final AdminChatMessage message;
  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: message.senderType == 'customer' ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        width: 420,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: message.senderType == 'customer' ? const Color(AppColors.surface) : const Color(AppColors.surface),
            borderRadius: BorderRadius.circular(10)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message.senderLabel,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Color(AppColors.darkBlue))),
            const SizedBox(height: 4),
            if (message.body.isNotEmpty) Text(message.body),
            if (message.attachmentName.isNotEmpty)
              Text('مرفق: ${message.attachmentName}',
                  style: const TextStyle(color: Color(AppColors.textSecondary), fontSize: 12)),
            const SizedBox(height: 4),
            Text(_supportDate(message.sentAt),
                style: const TextStyle(fontSize: 10, color: Color(AppColors.textSecondary))),
          ],
        ),
      ),
    );
  }
}

class _SupportTitle extends StatelessWidget {
  const _SupportTitle({required this.title, required this.subtitle});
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

class _SupportStats extends StatelessWidget {
  const _SupportStats({required this.items});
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

class _ComplaintFilters extends StatelessWidget {
  const _ComplaintFilters(
      {required this.search,
      required this.status,
      required this.complaintType,
      required this.onSearch,
      required this.onStatus,
      required this.onType});
  final TextEditingController search;
  final String? status, complaintType;
  final VoidCallback onSearch;
  final ValueChanged<String?> onStatus, onType;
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
                width: 280,
                child: TextField(
                    controller: search,
                    onSubmitted: (_) => onSearch(),
                    decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'ابحث في التذاكر'))),
            FilledButton.icon(
                onPressed: onSearch, icon: const Icon(Icons.filter_alt_outlined), label: const Text('تصفية')),
            _SupportDropdown(
                value: status,
                hint: 'كل الحالات',
                options: const [
                  ('pending', 'قيد الانتظار'),
                  ('under_review', 'قيد المراجعة'),
                  ('resolved', 'تم الحل'),
                  ('rejected', 'مرفوضة')
                ],
                onChanged: onStatus),
            _SupportDropdown(
                value: complaintType,
                hint: 'كل الأنواع',
                options: const [
                  ('product', 'منتج'),
                  ('service', 'خدمة'),
                  ('payment', 'دفع'),
                  ('vendor', 'تاجر'),
                  ('other', 'أخرى')
                ],
                onChanged: onType),
          ],
        ),
      ),
    );
  }
}

class _ChatFilters extends StatelessWidget {
  const _ChatFilters({required this.search, required this.unreadOnly, required this.onSearch, required this.onUnread});
  final TextEditingController search;
  final bool unreadOnly;
  final VoidCallback onSearch;
  final ValueChanged<bool> onUnread;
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
                    decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search), labelText: 'ابحث باسم العميل أو التاجر'))),
            FilledButton.icon(
                onPressed: onSearch, icon: const Icon(Icons.filter_alt_outlined), label: const Text('تصفية')),
            FilterChip(label: const Text('غير المقروءة فقط'), selected: unreadOnly, onSelected: onUnread),
          ],
        ),
      ),
    );
  }
}

class _SupportDropdown extends StatelessWidget {
  const _SupportDropdown({required this.value, required this.hint, required this.options, required this.onChanged});
  final String? value;
  final String hint;
  final List<(String, String)> options;
  final ValueChanged<String?> onChanged;
  @override
  Widget build(BuildContext context) => DropdownButton<String>(
        value: value ?? '',
        hint: Text(hint),
        items: [
          DropdownMenuItem<String>(value: '', child: Text(hint)),
          ...options.map((item) => DropdownMenuItem<String>(value: item.$1, child: Text(item.$2))),
        ],
        onChanged: (selected) => onChanged(selected == null || selected.isEmpty ? null : selected),
      );
}

class _SupportPagination extends StatelessWidget {
  const _SupportPagination({required this.meta, required this.onPage});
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

class _SupportChip extends StatelessWidget {
  const _SupportChip({required this.status, required this.label});
  final String status, label;
  @override
  Widget build(BuildContext context) => Chip(
      label:
          Text(label, style: TextStyle(fontSize: 11, color: _supportStatusColor(status), fontWeight: FontWeight.w700)),
      backgroundColor: _supportStatusColor(status).withOpacity(0.10),
      side: BorderSide.none,
      visualDensity: VisualDensity.compact);
}

class _SupportDetail extends StatelessWidget {
  const _SupportDetail(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 120, child: Text('$label:', style: const TextStyle(fontWeight: FontWeight.w700))),
        Expanded(child: Text(value.isEmpty ? 'غير متوفر' : value))
      ]));
}

class _SupportEmpty extends StatelessWidget {
  const _SupportEmpty({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.all(40),
      child: Center(child: Text(text, style: const TextStyle(color: Color(AppColors.textSecondary)))));
}

class _SupportError extends StatelessWidget {
  const _SupportError({required this.message, required this.retry});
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

Color _supportStatusColor(String status) => switch (status) {
      'resolved' => const Color(AppColors.success),
      'rejected' => const Color(AppColors.error),
      'under_review' => const Color(AppColors.orange),
      _ => const Color(0xFF7F8C8D)
    };
String _supportDate(DateTime? value) => value == null
    ? 'غير محدد'
    : '${value.year}/${value.month.toString().padLeft(2, '0')}/${value.day.toString().padLeft(2, '0')} ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
