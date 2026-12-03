import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../controllers/admin_system_controllers.dart';
import '../models/admin_system_models.dart';

class ManageNotificationsScreen extends StatefulWidget {
  const ManageNotificationsScreen({super.key});
  @override
  State<ManageNotificationsScreen> createState() => _ManageNotificationsScreenState();
}

class _ManageNotificationsScreenState extends State<ManageNotificationsScreen> {
  late final AdminNotificationsController _controller;
  final _search = TextEditingController();
  @override
  void initState() {
    super.initState();
    _controller = AdminNotificationsController();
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
        if (_controller.state == AdminSystemState.loading && data == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_controller.state == AdminSystemState.error && data == null) {
          return _SystemError(
              message: _controller.errorMessage ?? 'تعذر تحميل الإشعارات.', retry: () => _controller.load());
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _SystemTitle(title: 'الإشعارات الإدارية', subtitle: 'متابعة تنبيهات الإدارة وتعليمها كمقروءة'),
              _SystemStats(items: [('الإجمالي', data!.total), ('غير المقروءة', data.unread)]),
              const SizedBox(height: 18),
              Card(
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
                              controller: _search,
                              onSubmitted: (_) {
                                _controller.search = _search.text;
                                _controller.load();
                              },
                              decoration: const InputDecoration(
                                  prefixIcon: Icon(Icons.search), labelText: 'ابحث في الإشعارات'))),
                      FilledButton.icon(
                          onPressed: () {
                            _controller.search = _search.text;
                            _controller.load();
                          },
                          icon: const Icon(Icons.filter_alt_outlined),
                          label: const Text('تصفية')),
                      FilterChip(
                          label: const Text('غير المقروءة فقط'),
                          selected: _controller.unreadOnly,
                          onSelected: (value) {
                            _controller.unreadOnly = value;
                            _controller.load();
                          }),
                      OutlinedButton.icon(
                          onPressed: _controller.readAll,
                          icon: const Icon(Icons.done_all),
                          label: const Text('قراءة الكل')),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Card(
                  child: data.items.isEmpty
                      ? const _SystemEmpty(text: 'لا توجد إشعارات مطابقة.')
                      : Column(
                          children: data.items
                              .map((item) => _NotificationRow(item: item, onRead: () => _controller.read(item.id)))
                              .toList())),
              _SystemPagination(meta: data.meta, onPage: (page) => _controller.load(page: page)),
            ],
          ),
        );
      },
    );
  }
}

class AdminReportsScreen extends StatefulWidget {
  const AdminReportsScreen({super.key});
  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> {
  late final AdminReportsController _controller;
  @override
  void initState() {
    super.initState();
    _controller = AdminReportsController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        final data = _controller.data;
        if (_controller.state == AdminSystemState.loading && data == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_controller.state == AdminSystemState.error && data == null) {
          return _SystemError(
              message: _controller.errorMessage ?? 'تعذر تحميل التقارير.', retry: () => _controller.load());
        }
        return _reportsContent(context, data!);
      });
  Widget _reportsContent(BuildContext context, AdminReportData data) {
    final summary = data.summary;
    return SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Expanded(
                child: _SystemTitle(
                    title: 'التقارير والتحليلات', subtitle: 'مؤشرات تشغيلية مبنية على بيانات المنصة الفعلية')),
            DropdownButton<String>(
                value: _controller.period,
                items: const [
                  DropdownMenuItem(value: 'today', child: Text('اليوم')),
                  DropdownMenuItem(value: 'week', child: Text('هذا الأسبوع')),
                  DropdownMenuItem(value: 'month', child: Text('هذا الشهر')),
                  DropdownMenuItem(value: 'year', child: Text('هذه السنة')),
                  DropdownMenuItem(value: 'all', child: Text('كل الفترات'))
                ],
                onChanged: (value) {
                  if (value == null) return;
                  _controller.period = value;
                  _controller.load();
                })
          ]),
          _SystemStats(items: [
            ('الإيرادات', _doubleSystem(summary['revenue']).round()),
            ('الطلبات', _intSystemScreen(summary['orders'])),
            ('المكتملة', _intSystemScreen(summary['completed_orders'])),
            ('الخدمات', _intSystemScreen(summary['service_requests'])),
            ('الشكاوى المفتوحة', _intSystemScreen(data.complaints['open']))
          ]),
          const SizedBox(height: 18),
          _ReportSection(
              title: 'أفضل التجار',
              children: data.topVendors.isEmpty
                  ? [const _SystemEmpty(text: 'لا توجد بيانات كافية.')]
                  : data.topVendors
                      .map((item) => ListTile(
                          title: Text(_strSystemScreen(item['name'])),
                          subtitle: Text(
                              '${_intSystemScreen(item['products_count'])} منتج • ${_intSystemScreen(item['services_count'])} خدمة'),
                          trailing: Text(_strSystemScreen(item['status']))))
                      .toList()),
          const SizedBox(height: 14),
          _ReportSection(
              title: 'أفضل المنتجات',
              children: data.topProducts.isEmpty
                  ? [const _SystemEmpty(text: 'لا توجد مبيعات بعد.')]
                  : data.topProducts
                      .map((item) => ListTile(
                          title: Text(_strSystemScreen(item['name'])),
                          subtitle: Text(
                              '${_intSystemScreen(item['sales_quantity'])} مبيعات • ${_doubleSystem(item['sales_total']).toStringAsFixed(2)} ر.س'),
                          trailing: Text(_strSystemScreen(item['vendor_name']))))
                      .toList()),
          const SizedBox(height: 14),
          _ReportSection(title: 'حالة الشكاوى', children: [
            ListTile(title: const Text('الإجمالي'), trailing: Text('${_intSystemScreen(data.complaints['total'])}')),
            ListTile(title: const Text('تم الحل'), trailing: Text('${_intSystemScreen(data.complaints['resolved'])}')),
            ListTile(title: const Text('مرفوضة'), trailing: Text('${_intSystemScreen(data.complaints['rejected'])}'))
          ])
        ]));
  }
}

class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({super.key});
  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  late final AdminSettingsController _controller;
  final Map<String, dynamic> _values = {};
  @override
  void initState() {
    super.initState();
    _controller = AdminSettingsController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        final data = _controller.data;
        if (_controller.state == AdminSystemState.loading && data == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_controller.state == AdminSystemState.error && data == null) {
          return _SystemError(
              message: _controller.errorMessage ?? 'تعذر تحميل الإعدادات.', retry: () => _controller.load());
        }
        if (_values.isEmpty) {
          for (final setting in data!.settings) {
            _values[setting.key] = setting.value;
          }
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _SystemTitle(title: 'إعدادات النظام', subtitle: 'إدارة إعدادات المنصة العامة بصورة ديناميكية'),
              ...data!.settings.map((setting) => _SettingTile(
                  setting: setting,
                  value: _values[setting.key],
                  onChanged: (value) => setState(() => _values[setting.key] = value))),
              const SizedBox(height: 12),
              Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FilledButton.icon(
                      onPressed: () => _controller.update(_values),
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('حفظ الإعدادات'))),
            ],
          ),
        );
      },
    );
  }
}

class RolesPermissionsScreen extends StatefulWidget {
  const RolesPermissionsScreen({super.key});
  @override
  State<RolesPermissionsScreen> createState() => _RolesPermissionsScreenState();
}

class _RolesPermissionsScreenState extends State<RolesPermissionsScreen> {
  late final AdminRolesController _controller;
  int? _selectedRoleId;
  final Set<int> _selectedPermissions = {};
  @override
  void initState() {
    super.initState();
    _controller = AdminRolesController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        final data = _controller.data;
        if (_controller.state == AdminSystemState.loading && data == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_controller.state == AdminSystemState.error && data == null) {
          return _SystemError(
              message: _controller.errorMessage ?? 'تعذر تحميل الأدوار.', retry: () => _controller.load());
        }
        final roles = data!.roles;
        if (roles.isEmpty) return const _SystemEmpty(text: 'لا توجد أدوار معرفة.');
        final selected = roles.firstWhere((role) => role.id == _selectedRoleId, orElse: () => roles.first);
        if (_selectedRoleId != selected.id) {
          _selectedRoleId = selected.id;
          _selectedPermissions
            ..clear()
            ..addAll(selected.permissions.map((permission) => permission.id));
        }
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 280,
                child: Card(
                  child: Column(
                    children: [
                      const Padding(
                          padding: EdgeInsets.all(16),
                          child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Text('الأدوار', style: TextStyle(fontWeight: FontWeight.w800)))),
                      ...roles.map((role) => ListTile(
                          selected: role.id == selected.id,
                          onTap: () => setState(() {
                                _selectedRoleId = role.id;
                                _selectedPermissions
                                  ..clear()
                                  ..addAll(role.permissions.map((permission) => permission.id));
                              }),
                          title: Text(role.name),
                          subtitle: Text('${role.usersCount} مستخدم'),
                          trailing: role.locked ? const Icon(Icons.lock_outline, size: 16) : null)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(selected.name,
                            style: const TextStyle(
                                fontSize: 22, fontWeight: FontWeight.w800, color: Color(AppColors.darkBlue))),
                        const SizedBox(height: 4),
                        Text(selected.description),
                        const Divider(height: 28),
                        ...data.permissions.map((permission) => CheckboxListTile(
                            value: _selectedPermissions.contains(permission.id),
                            onChanged: selected.locked
                                ? null
                                : (value) => setState(() {
                                      if (value == true) {
                                        _selectedPermissions.add(permission.id);
                                      } else {
                                        _selectedPermissions.remove(permission.id);
                                      }
                                    }),
                            title: Text(permission.name),
                            subtitle: Text('${permission.module} • ${permission.slug}'),
                            controlAffinity: ListTileControlAffinity.leading)),
                        if (!selected.locked)
                          Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: FilledButton.icon(
                                  onPressed: () =>
                                      _controller.updatePermissions(selected.id, _selectedPermissions.toList()),
                                  icon: const Icon(Icons.save_outlined),
                                  label: const Text('حفظ الصلاحيات'))),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class AdminProfileScreen extends StatefulWidget {
  const AdminProfileScreen({super.key});
  @override
  State<AdminProfileScreen> createState() => _AdminProfileScreenState();
}

class _AdminProfileScreenState extends State<AdminProfileScreen> {
  late final AdminProfileController _controller;
  final _name = TextEditingController(), _email = TextEditingController(), _phone = TextEditingController();
  final _current = TextEditingController(), _next = TextEditingController(), _confirm = TextEditingController();
  bool _synced = false;
  @override
  void initState() {
    super.initState();
    _controller = AdminProfileController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load());
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        final user = _controller.user;
        if (_controller.state == AdminSystemState.loading && user == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_controller.state == AdminSystemState.error && user == null) {
          return _SystemError(
              message: _controller.errorMessage ?? 'تعذر تحميل الملف الشخصي.', retry: () => _controller.load());
        }
        if (!_synced) {
          _name.text = _strSystemScreen(user!['name']);
          _email.text = _strSystemScreen(user['email']);
          _phone.text = _strSystemScreen(user['phone']);
          _synced = true;
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _SystemTitle(title: 'الملف الشخصي', subtitle: 'تحديث بيانات حساب مدير المنصة وكلمة المرور'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      TextField(controller: _name, decoration: const InputDecoration(labelText: 'الاسم')),
                      const SizedBox(height: 12),
                      TextField(controller: _email, decoration: const InputDecoration(labelText: 'البريد الإلكتروني')),
                      const SizedBox(height: 12),
                      TextField(controller: _phone, decoration: const InputDecoration(labelText: 'رقم الهاتف')),
                      const SizedBox(height: 16),
                      Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: FilledButton(
                              onPressed: () =>
                                  _controller.update({'name': _name.text, 'email': _email.text, 'phone': _phone.text}),
                              child: const Text('حفظ البيانات'))),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      const Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text('تغيير كلمة المرور', style: TextStyle(fontWeight: FontWeight.w800))),
                      const SizedBox(height: 12),
                      TextField(
                          controller: _current,
                          obscureText: true,
                          decoration: const InputDecoration(labelText: 'كلمة المرور الحالية')),
                      const SizedBox(height: 12),
                      TextField(
                          controller: _next,
                          obscureText: true,
                          decoration: const InputDecoration(labelText: 'كلمة المرور الجديدة')),
                      const SizedBox(height: 12),
                      TextField(
                          controller: _confirm,
                          obscureText: true,
                          decoration: const InputDecoration(labelText: 'تأكيد كلمة المرور')),
                      const SizedBox(height: 16),
                      Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: FilledButton(
                              onPressed: () => _controller.changePassword(
                                  current: _current.text, next: _next.text, confirmation: _confirm.text),
                              child: const Text('تغيير كلمة المرور'))),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.item, required this.onRead});
  final AdminNotificationItem item;
  final VoidCallback onRead;
  @override
  Widget build(BuildContext context) => ListTile(
      onTap: item.isRead ? null : onRead,
      leading: Icon(item.isRead ? Icons.notifications_none : Icons.notifications_active,
          color: item.isRead ? const Color(AppColors.textSecondary) : const Color(AppColors.orange)),
      title: Text(item.title, style: TextStyle(fontWeight: item.isRead ? FontWeight.w400 : FontWeight.w800)),
      subtitle: Text(item.body),
      trailing: Text(_dateSystemScreen(item.createdAt),
          style: const TextStyle(fontSize: 11, color: Color(AppColors.textSecondary))));
}

class _ReportSection extends StatelessWidget {
  const _ReportSection({required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Card(
      child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(AppColors.darkBlue))),
            const Divider(),
            ...children
          ])));
}

class _SettingTile extends StatelessWidget {
  const _SettingTile({required this.setting, required this.value, required this.onChanged});
  final AdminSystemSetting setting;
  final dynamic value;
  final ValueChanged<dynamic> onChanged;
  @override
  Widget build(BuildContext context) {
    if (setting.type == 'boolean') {
      return SwitchListTile(
          title: Text(setting.label), subtitle: Text(setting.group), value: value == true, onChanged: onChanged);
    }
    return Card(
        child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: TextFormField(
                initialValue: value?.toString() ?? '',
                decoration: InputDecoration(labelText: setting.label, helperText: setting.group),
                onChanged: onChanged)));
  }
}

class _SystemTitle extends StatelessWidget {
  const _SystemTitle({required this.title, required this.subtitle});
  final String title, subtitle;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Color(AppColors.darkBlue))),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(color: Color(AppColors.textSecondary))),
        ],
      ),
    );
  }
}

class _SystemStats extends StatelessWidget {
  const _SystemStats({required this.items});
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

class _SystemPagination extends StatelessWidget {
  const _SystemPagination({required this.meta, required this.onPage});
  final AdminSystemPagination meta;
  final ValueChanged<int> onPage;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton(
            onPressed: meta.currentPage > 1 ? () => onPage(meta.currentPage - 1) : null,
            icon: const Icon(Icons.chevron_right)),
        Text('صفحة ${meta.currentPage} من ${meta.lastPage}'),
        IconButton(
            onPressed: meta.currentPage < meta.lastPage ? () => onPage(meta.currentPage + 1) : null,
            icon: const Icon(Icons.chevron_left))
      ]));
}

class _SystemEmpty extends StatelessWidget {
  const _SystemEmpty({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.all(34),
      child: Center(child: Text(text, style: const TextStyle(color: Color(AppColors.textSecondary)))));
}

class _SystemError extends StatelessWidget {
  const _SystemError({required this.message, required this.retry});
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

String _strSystemScreen(dynamic value) => value == null ? '' : value.toString();
int _intSystemScreen(dynamic value) => value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? 0;
double _doubleSystem(dynamic value) => value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '') ?? 0;
String _dateSystemScreen(DateTime? value) => value == null
    ? ''
    : '${value.year}/${value.month.toString().padLeft(2, '0')}/${value.day.toString().padLeft(2, '0')}';
