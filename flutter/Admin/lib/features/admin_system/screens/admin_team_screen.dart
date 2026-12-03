import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../services/admin_team_service.dart';

/// Admin team management: accounts, roles, sessions and password resets.
///
/// Every safety rule (no self role change, last Super Admin protection,
/// separation of duties) is enforced by the backend; this screen only mirrors
/// them with clear feedback.
class AdminTeamScreen extends StatefulWidget {
  const AdminTeamScreen({super.key});

  @override
  State<AdminTeamScreen> createState() => _AdminTeamScreenState();
}

class _AdminTeamScreenState extends State<AdminTeamScreen> {
  final AdminTeamService _service = AdminTeamService();
  final TextEditingController _search = TextEditingController();

  bool _loading = true;
  bool _busy = false;
  String? _error;
  List<AdminTeamMember> _members = const <AdminTeamMember>[];
  List<AdminRoleOption> _roles = const <AdminRoleOption>[];
  Map<String, int> _stats = const <String, int>{};
  int _page = 1;
  int _lastPage = 1;
  int _total = 0;
  String? _statusFilter;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({int page = 1, bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final List<Object> results = await Future.wait(<Future<Object>>[
        _service.fetch(search: _search.text, status: _statusFilter, page: page),
        _roles.isEmpty ? _service.fetchRoles() : Future<Object>.value(_roles),
      ]);
      if (!mounted) return;
      final AdminTeamPage teamPage = results[0] as AdminTeamPage;
      setState(() {
        _members = teamPage.items;
        _stats = teamPage.stats;
        _page = teamPage.currentPage;
        _lastPage = teamPage.lastPage;
        _total = teamPage.total;
        _roles = results[1] as List<AdminRoleOption>;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  void _snack(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? const Color(AppColors.error) : const Color(AppColors.success),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _members.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _members.isEmpty) {
      return _ErrorState(message: _error!, onRetry: () => _load());
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool compact = constraints.maxWidth < 820;
        return Stack(
          children: <Widget>[
            RefreshIndicator(
              onRefresh: () => _load(page: _page, silent: true),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.all(compact ? 14 : 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _header(context, compact),
                    const SizedBox(height: 14),
                    _statsRow(context),
                    const SizedBox(height: 14),
                    _filters(context, compact),
                    const SizedBox(height: 12),
                    if (_members.isEmpty)
                      _emptyState(context)
                    else if (compact)
                      Column(
                        children: <Widget>[
                          for (final AdminTeamMember member in _members) ...<Widget>[
                            _memberCard(context, member),
                            const SizedBox(height: 10),
                          ],
                        ],
                      )
                    else
                      _memberTable(context),
                    const SizedBox(height: 14),
                    _pagination(context),
                  ],
                ),
              ),
            ),
            if (_busy)
              const Positioned.fill(
                child: ColoredBox(
                  color: Color(0x33000000),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _header(BuildContext context, bool compact) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'فريق الإدارة',
                style: TextStyle(
                  fontSize: compact ? 20 : 24,
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'إدارة الحسابات الإدارية وأدوارها وجلساتها وإعادة تعيين كلمات المرور.',
                style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        FilledButton.icon(
          onPressed: _roles.isEmpty ? null : _openCreateDialog,
          icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
          label: Text(compact ? 'إضافة' : 'إضافة حساب إداري'),
        ),
      ],
    );
  }

  Widget _statsRow(BuildContext context) {
    final List<(String, String, IconData, Color)> cards = <(String, String, IconData, Color)>[
      ('إجمالي الحسابات', '${_stats['total'] ?? 0}', Icons.groups_outlined, const Color(AppColors.brandBurgundy)),
      ('نشطة', '${_stats['active'] ?? 0}', Icons.check_circle_outline, const Color(AppColors.success)),
      ('موقوفة', '${_stats['suspended'] ?? 0}', Icons.pause_circle_outline, const Color(AppColors.error)),
      ('Super Admin', '${_stats['super_admins'] ?? 0}', Icons.verified_user_outlined, const Color(0xFF7A5AF8)),
      ('الأدوار', '${_stats['roles'] ?? _roles.length}', Icons.badge_outlined, const Color(0xFF2D8CFF)),
    ];
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: <Widget>[
        for (final (String label, String value, IconData icon, Color color) in cards)
          Container(
            width: 168,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Theme.of(context).colorScheme.surfaceContainerHighest
                  : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Theme.of(context).colorScheme.outline.withOpacity(0.6)),
            ),
            child: Row(
              children: <Widget>[
                Icon(icon, size: 20, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _filters(BuildContext context, bool compact) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        SizedBox(
          width: compact ? double.infinity : 300,
          child: TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _load(),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'ابحث بالاسم أو البريد أو الهاتف…',
              prefixIcon: const Icon(Icons.search_rounded, size: 18),
              suffixIcon: IconButton(
                tooltip: 'بحث',
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                onPressed: () => _load(),
              ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
        SizedBox(
          width: 170,
          child: DropdownButtonFormField<String?>(
            value: _statusFilter,
            isDense: true,
            decoration: InputDecoration(
              labelText: 'الحالة',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
            items: const <DropdownMenuItem<String?>>[
              DropdownMenuItem<String?>(value: null, child: Text('الكل')),
              DropdownMenuItem<String?>(value: 'active', child: Text('نشط')),
              DropdownMenuItem<String?>(value: 'suspended', child: Text('موقوف')),
            ],
            onChanged: (String? value) {
              setState(() => _statusFilter = value);
              _load();
            },
          ),
        ),
        OutlinedButton.icon(
          onPressed: _loading ? null : () => _load(page: _page, silent: true),
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('تحديث'),
        ),
      ],
    );
  }

  Widget _emptyState(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? Theme.of(context).colorScheme.surfaceContainerHighest
            : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).colorScheme.outline.withOpacity(0.6)),
      ),
      child: const Column(
        children: <Widget>[
          Icon(Icons.manage_accounts_outlined, size: 40),
          SizedBox(height: 10),
          Text('لا يوجد حساب إداري مطابق للبحث.', textAlign: TextAlign.center),
        ],
      ),
    );
  }

  Widget _memberTable(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? Theme.of(context).colorScheme.surfaceContainerHighest
            : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).colorScheme.outline.withOpacity(0.6)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowHeight: 46,
          dataRowMinHeight: 54,
          dataRowMaxHeight: 64,
          columns: const <DataColumn>[
            DataColumn(label: Text('الحساب')),
            DataColumn(label: Text('الأدوار')),
            DataColumn(label: Text('الحالة')),
            DataColumn(label: Text('الجلسات')),
            DataColumn(label: Text('آخر دخول')),
            DataColumn(label: Text('الإجراءات')),
          ],
          rows: <DataRow>[
            for (final AdminTeamMember member in _members)
              DataRow(
                cells: <DataCell>[
                  DataCell(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(member.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(
                          member.email,
                          style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  DataCell(
                    SizedBox(
                      width: 190,
                      child: Text(
                        member.rolesLabel,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                  DataCell(_statusChip(member.status)),
                  DataCell(Text('${member.sessionsCount}')),
                  DataCell(Text(_formatDate(member.lastLoginAt))),
                  DataCell(_actions(member)),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _memberCard(BuildContext context, AdminTeamMember member) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? Theme.of(context).colorScheme.surfaceContainerHighest
            : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).colorScheme.outline.withOpacity(0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              CircleAvatar(
                radius: 18,
                backgroundColor: const Color(AppColors.brandBurgundy).withOpacity(0.12),
                child: Text(
                  member.name.isEmpty ? 'A' : member.name.characters.first,
                  style: const TextStyle(
                    color: Color(AppColors.brandBurgundy),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(member.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text(
                      member.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              _statusChip(member.status),
            ],
          ),
          const SizedBox(height: 8),
          Text(member.rolesLabel, style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 6),
          Text(
            'الجلسات: ${member.sessionsCount} · آخر دخول: ${_formatDate(member.lastLoginAt)}',
            style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                OutlinedButton(
                  onPressed: () => _openRolesDialog(member),
                  child: const Text('الأدوار'),
                ),
                OutlinedButton(
                  onPressed: () => _toggleStatus(member),
                  child: Text(member.status == 'active' ? 'تعليق' : 'تفعيل'),
                ),
                OutlinedButton(
                  onPressed: () => _showSessions(member),
                  child: const Text('الجلسات'),
                ),
                OutlinedButton(
                  onPressed: () => _resetPassword(member),
                  child: const Text('كلمة المرور'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusChip(String status) {
    final bool active = status == 'active';
    final Color color = active ? const Color(AppColors.success) : const Color(AppColors.error);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        active ? 'نشط' : (status == 'suspended' ? 'موقوف' : status),
        style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _actions(AdminTeamMember member) {
    return PopupMenuButton<String>(
      tooltip: 'إجراءات الحساب',
      onSelected: (String value) {
        switch (value) {
          case 'roles':
            _openRolesDialog(member);
            break;
          case 'status':
            _toggleStatus(member);
            break;
          case 'sessions':
            _showSessions(member);
            break;
          case 'password':
            _resetPassword(member);
            break;
        }
      },
      itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
        const PopupMenuItem<String>(value: 'roles', child: Text('تعديل الأدوار')),
        PopupMenuItem<String>(
          value: 'status',
          child: Text(member.status == 'active' ? 'تعليق الحساب' : 'إعادة التفعيل'),
        ),
        const PopupMenuItem<String>(value: 'sessions', child: Text('الجلسات النشطة')),
        const PopupMenuItem<String>(value: 'password', child: Text('إعادة تعيين كلمة المرور')),
      ],
    );
  }

  Widget _pagination(BuildContext context) {
    return Row(
      children: <Widget>[
        Text(
          'إجمالي $_total حساب · صفحة $_page من $_lastPage',
          style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const Spacer(),
        IconButton(
          tooltip: 'السابق',
          onPressed: _page > 1 ? () => _load(page: _page - 1) : null,
          icon: const Icon(Icons.chevron_right_rounded),
        ),
        IconButton(
          tooltip: 'التالي',
          onPressed: _page < _lastPage ? () => _load(page: _page + 1) : null,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
      ],
    );
  }

  // ------------------------------------------------------------------ actions

  Future<void> _openCreateDialog() async {
    final TextEditingController name = TextEditingController();
    final TextEditingController email = TextEditingController();
    final TextEditingController phone = TextEditingController();
    final Set<String> selected = <String>{};
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('إضافة حساب إداري'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    TextFormField(
                      controller: name,
                      decoration: const InputDecoration(labelText: 'الاسم الكامل *'),
                      validator: (String? value) =>
                          (value == null || value.trim().isEmpty) ? 'الاسم مطلوب' : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'البريد الإلكتروني *'),
                      validator: (String? value) {
                        final String text = value?.trim() ?? '';
                        if (text.isEmpty) return 'البريد مطلوب';
                        if (!text.contains('@') || !text.contains('.')) return 'بريد غير صالح';
                        return null;
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: phone,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(labelText: 'الهاتف (اختياري)'),
                    ),
                    const SizedBox(height: 14),
                    const Text('الأدوار *', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                    const SizedBox(height: 6),
                    StatefulBuilder(
                      builder: (BuildContext context, void Function(void Function()) setLocal) {
                        return Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: <Widget>[
                            for (final AdminRoleOption role in _roles)
                              Tooltip(
                                message: role.description,
                                child: FilterChip(
                                  selected: selected.contains(role.slug),
                                  label: Text(role.isDangerous ? '${role.name} ⚠' : role.name),
                                  onSelected: (bool value) {
                                    setLocal(() {
                                      if (value) {
                                        selected.add(role.slug);
                                      } else {
                                        selected.remove(role.slug);
                                      }
                                    });
                                  },
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() != true) return;
                if (selected.isEmpty) {
                  _snack('اختر دوراً واحداً على الأقل.', error: true);
                  return;
                }
                Navigator.pop(dialogContext, true);
              },
              child: const Text('إنشاء الحساب'),
            ),
          ],
        ),
      ),
    );

    name.dispose();
    email.dispose();
    phone.dispose();
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      final ({AdminTeamMember member, String? temporaryPassword}) result = await _service.create(
        name: name.text.trim(),
        email: email.text.trim(),
        phone: phone.text,
        roles: selected.toList(),
      );
      _snack('تم إنشاء الحساب الإداري.');
      if (result.temporaryPassword != null) {
        await _showPassword('كلمة مرور مؤقتة للحساب ${result.member.email}', result.temporaryPassword!);
      }
      await _load();
    } catch (error) {
      _snack(_friendlyError(error), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openRolesDialog(AdminTeamMember member) async {
    final Set<String> selected = member.roleSlugs.toSet();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (BuildContext context, void Function(void Function()) setDialogState) {
            return AlertDialog(
              title: Text('أدوار ${member.name}'),
              content: SizedBox(
                width: 480,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'صلاحيات الحساب = اتحاد صلاحيات الأدوار المحددة. تُطبَّق على الباك إند فوراً.',
                        style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          for (final AdminRoleOption role in _roles)
                            Tooltip(
                              message: role.description,
                              child: FilterChip(
                                selected: selected.contains(role.slug),
                                label: Text(
                                  role.isDangerous ? '${role.name} ⚠' : role.name,
                                ),
                                onSelected: (bool value) {
                                  setDialogState(() {
                                    if (value) {
                                      selected.add(role.slug);
                                    } else {
                                      selected.remove(role.slug);
                                    }
                                  });
                                },
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: <Widget>[
                TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
                FilledButton(
                  onPressed: ()
                      {
                    if (selected.isEmpty) {
                      _snack('يجب أن يبقى للحساب دور واحد على الأقل.', error: true);
                      return;
                    }
                    Navigator.pop(dialogContext, true);
                  },
                  child: const Text('حفظ الأدوار'),
                ),
              ],
            );
          },
        ),
      ),
    );

    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      await _service.updateRoles(member.id, selected.toList());
      _snack('تم تحديث أدوار الحساب.');
      await _load();
    } catch (error) {
      _snack(_friendlyError(error), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleStatus(AdminTeamMember member) async {
    final bool suspending = member.status == 'active';
    final TextEditingController reason = TextEditingController();

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(suspending ? 'تعليق الحساب' : 'إعادة تفعيل الحساب'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                suspending
                    ? 'سيتم تعليق الحساب وإنهاء جميع جلساته فوراً، وسيستلم إشعاراً.'
                    : 'سيتم إعادة تفعيل الحساب.',
                style: const TextStyle(fontSize: 12.5),
              ),
              if (suspending) ...<Widget>[
                const SizedBox(height: 12),
                TextField(
                  controller: reason,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'سبب التعليق *',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ],
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
            FilledButton(
              style: suspending
                  ? FilledButton.styleFrom(backgroundColor: const Color(AppColors.error))
                  : null,
              onPressed: () {
                if (suspending && reason.text.trim().isEmpty) {
                  _snack('سبب التعليق إلزامي.', error: true);
                  return;
                }
                Navigator.pop(dialogContext, true);
              },
              child: Text(suspending ? 'تعليق' : 'تفعيل'),
            ),
          ],
        ),
      ),
    );

    reason.dispose();
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      await _service.updateStatus(
        member.id,
        status: suspending ? 'suspended' : 'active',
        reason: suspending ? reason.text.trim() : null,
      );
      _snack(suspending ? 'تم تعليق الحساب وإنهاء جلساته.' : 'تم تفعيل الحساب.');
      await _load();
    } catch (error) {
      _snack(_friendlyError(error), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword(AdminTeamMember member) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('إعادة تعيين كلمة المرور'),
          content: Text(
            'سيتم توليد كلمة مرور مؤقتة للحساب ${member.email} وإنهاء جميع جلساته. تظهر الكلمة مرة واحدة فقط.',
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('إعادة التعيين'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;

    setState(() => _busy = true);
    try {
      final String? password = await _service.resetPassword(member.id);
      if (password != null && password.isNotEmpty) {
        await _showPassword('كلمة مرور مؤقتة لـ ${member.email}', password);
      }
      await _load();
    } catch (error) {
      _snack(_friendlyError(error), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showSessions(AdminTeamMember member) async {
    List<AdminSession> sessions = const <AdminSession>[];
    try {
      sessions = await _service.sessions(member.id);
    } catch (error) {
      _snack(_friendlyError(error), error: true);
      return;
    }
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (BuildContext context, void Function(void Function()) setDialogState) {
            return AlertDialog(
              title: Text('جلسات ${member.name}'),
              content: SizedBox(
                width: 480,
                child: sessions.isEmpty
                    ? const Text('لا توجد جلسات نشطة.')
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          for (final AdminSession session in sessions)
                            ListTile(
                              dense: true,
                              leading: const Icon(Icons.devices_other_rounded, size: 18),
                              title: Text(session.name),
                              subtitle: Text(
                                'أُنشئت: ${_formatDateTime(session.createdAt)} · آخر استخدام: ${_formatDateTime(session.lastUsedAt)}',
                                style: const TextStyle(fontSize: 10.5),
                              ),
                              trailing: IconButton(
                                tooltip: 'إنهاء الجلسة',
                                icon: const Icon(Icons.logout_rounded, size: 18),
                                onPressed: () async {
                                  await _service.revokeSessions(member.id, tokenId: session.id);
                                  setDialogState(() => sessions = sessions
                                      .where((AdminSession item) => item.id != session.id)
                                      .toList(growable: false));
                                  _snack('تم إنهاء الجلسة.');
                                  await _load(silent: true);
                                },
                              ),
                            ),
                        ],
                      ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: sessions.isEmpty
                      ? null
                      : () async {
                          await _service.revokeSessions(member.id);
                          setDialogState(() => sessions = const <AdminSession>[]);
                          _snack('تم إنهاء جميع الجلسات.');
                          await _load(silent: true);
                        },
                  child: const Text('إنهاء جميع الجلسات'),
                ),
                TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إغلاق')),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _showPassword(String title, String password) {
    return showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(AppColors.background),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(AppColors.border)),
                ),
                child: SelectableText(
                  password,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'تُعرض كلمة المرور مرة واحدة فقط. سلّمها للمستخدم بقناة آمنة واطلب تغييرها عند أول دخول.',
                style: TextStyle(fontSize: 11.5),
              ),
            ],
          ),
          actions: <Widget>[
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('تم'),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime? value) {
    if (value == null) return '—';
    return '${value.year}-${_two(value.month)}-${_two(value.day)}';
  }

  String _formatDateTime(DateTime? value) {
    if (value == null) return '—';
    return '${_formatDate(value)} ${_two(value.hour)}:${_two(value.minute)}';
  }

  String _two(int value) => value < 10 ? '0$value' : '$value';

  String _friendlyError(Object error) {
    final String raw = error.toString();
    return raw
        .replaceFirst('ApiException', '')
        .replaceFirst(RegExp(r'^\(\d+\):\s*'), '')
        .trim();
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.error_outline_rounded, size: 44, color: Color(AppColors.error)),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 14),
            OutlinedButton(onPressed: onRetry, child: const Text('إعادة المحاولة')),
          ],
        ),
      ),
    );
  }
}
