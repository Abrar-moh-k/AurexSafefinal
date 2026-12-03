import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/widgets/app_async_state.dart';
import '../models/admin_permission_matrix_models.dart';
import '../services/admin_permission_matrix_service.dart';

/// Permission Matrix — modules as rows, roles as columns, a checkbox per cell.
///
/// Design decisions that matter for correctness rather than looks:
///  * the grid is built from `GET /admin/permissions/matrix`, never from a local
///    copy of the permission list;
///  * each toggle is one API call and the cell is only updated after the server
///    confirms it (`setPermission` returns the row it now stores), so a failed
///    save cannot look applied;
///  * Super Admin rows are rendered read-only because the backend refuses edits
///    there — hiding the control is not the protection, the 422 is;
///  * granting anything in `sensitive_modules` asks for confirmation first,
///    because finance/settings/roles/audit rights are the ones that escalate.
class AdminPermissionMatrixScreen extends StatefulWidget {
  const AdminPermissionMatrixScreen({super.key, this.service});

  final AdminPermissionMatrixService? service;

  @override
  State<AdminPermissionMatrixScreen> createState() => _AdminPermissionMatrixScreenState();
}

class _AdminPermissionMatrixScreenState extends State<AdminPermissionMatrixScreen> {
  late final AdminPermissionMatrixService _service = widget.service ?? AdminPermissionMatrixService();

  AdminPermissionMatrix? _matrix;
  String? _error;
  bool _loading = true;
  final Set<String> _savingCells = <String>{};
  final Set<String> _expandedModules = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final matrix = await _service.fetch();
      if (!mounted) return;
      setState(() {
        _matrix = matrix;
        // open the modules that already have grants so the page is not a wall
        _expandedModules.addAll(matrix.modules.take(3).map((module) => module.module));
      });
    } catch (error) {
      if (mounted) setState(() => _error = _describe(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _describe(Object error) {
    if (error is ApiException) {
      if (error.statusCode == 403) return 'لا تملك صلاحية عرض أو تعديل مصفوفة الصلاحيات.';
      return error.message;
    }
    return 'تعذر تحميل مصفوفة الصلاحيات: $error';
  }

  bool _granted(AdminMatrixRole role, int permissionId) => role.permissionIds.contains(permissionId);

  Future<void> _toggle(AdminMatrixRole role, AdminMatrixPermission permission, String module) async {
    if (role.locked) return;
    final granted = !_granted(role, permission.id);
    final sensitive = _matrix?.sensitiveModules.contains(module) ?? false;

    if (granted && sensitive) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('منح صلاحية حساسة'),
          content: Text(
            'ستمنح الدور «${role.name}» صلاحية «${permission.name}» في وحدة «$module».\n'
            'هذه صلاحية مالية/أمنية حساسة. هل أنت متأكد؟',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('منح الصلاحية')),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    final cellKey = '${role.id}:${permission.id}';
    setState(() => _savingCells.add(cellKey));
    try {
      final updated = await _service.setPermission(
        roleId: role.id,
        permissionId: permission.id,
        granted: granted,
      );
      if (!mounted) return;
      setState(() {
        _matrix = AdminPermissionMatrix(
          modules: _matrix!.modules,
          roles: [
            for (final item in _matrix!.roles)
              if (item.id == updated.id) updated else item,
          ],
          sensitiveModules: _matrix!.sensitiveModules,
        );
      });
      _toast(granted ? 'تم منح الصلاحية.' : 'تم سحب الصلاحية.');
    } catch (error) {
      if (!mounted) return;
      // Nothing was applied locally, so the grid still shows the truth.
      _toast(_describe(error), error: true);
    } finally {
      if (mounted) setState(() => _savingCells.remove(cellKey));
    }
  }

  void _toast(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? const Color(AppColors.error) : null,
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const AppLoadingState(message: 'جارٍ تحميل مصفوفة الصلاحيات...');
    if (_matrix == null) return AppErrorState(message: _error ?? 'تعذر التحميل.', onRetry: _load);

    final matrix = _matrix!;
    final theme = Theme.of(context);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.grid_on_outlined, color: Color(AppColors.brandBurgundy)),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text('مصفوفة الصلاحيات',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  ),
                  IconButton(onPressed: _load, tooltip: 'تحديث', icon: const Icon(Icons.refresh)),
                ]),
                const SizedBox(height: 4),
                Text(
                  '${matrix.modules.length} وحدة • ${matrix.roles.length} دور. '
                  'كل تعديل يُحفظ فورًا ويُسجّل في سجل التدقيق.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                Row(children: [
                  const Icon(Icons.lock_outline, size: 14, color: Color(AppColors.textSecondary)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'الدور المقفل (Super Admin) للعرض فقط، ويرفض الخادم أي تعديل عليه.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ]),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          for (final module in matrix.modules) _moduleCard(module, matrix),
        ],
      ),
    );
  }

  Widget _moduleCard(AdminMatrixModule module, AdminPermissionMatrix matrix) {
    final theme = Theme.of(context);
    final isOpen = _expandedModules.contains(module.module);
    final sensitive = matrix.sensitiveModules.contains(module.module);
    final roleColumns = matrix.roles;
    final visibleRoles = roleColumns.take(1).toList();

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() {
              if (isOpen) {
                _expandedModules.remove(module.module);
              } else {
                _expandedModules.add(module.module);
              }
            }),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Row(children: [
                Icon(isOpen ? Icons.expand_less : Icons.expand_more, color: const Color(AppColors.textSecondary)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${module.label}  ·  ${module.permissions.length} صلاحية',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                if (sensitive)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(AppColors.error).withOpacity(.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text('حساسة',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(AppColors.error))),
                  ),
              ]),
            ),
          ),
          if (isOpen) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: LayoutBuilder(builder: (context, constraints) {
                // On narrow screens show one role at a time and let the user pick;
                // never squeeze seven columns into 320px.
                final rolesToShow = constraints.maxWidth < 620 ? visibleRoles : matrix.roles;
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Table(
                    defaultColumnWidth: const FixedColumnWidth(132),
                    columnWidths: {
                      0: const FixedColumnWidth(210),
                      for (var i = 0; i < rolesToShow.length; i++) i + 1: const FixedColumnWidth(132),
                    },
                    border: TableBorder(horizontalInside: BorderSide(color: theme.dividerColor.withOpacity(.4))),
                    children: [
                      TableRow(
                        decoration: BoxDecoration(
                          color: const Color(AppColors.border).withOpacity(.45),
                        ),
                        children: [
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                            child: Text('الصلاحية', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                          ),
                          for (final role in rolesToShow)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                              child: Row(children: [
                                if (role.locked)
                                  const Icon(Icons.lock_outline, size: 13, color: Color(AppColors.textSecondary)),
                                if (role.locked) const SizedBox(width: 4),
                                Expanded(
                                  child: Text(role.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                                ),
                              ]),
                            ),
                        ],
                      ),
                      for (final permission in module.permissions)
                        TableRow(children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(permission.name, style: const TextStyle(fontSize: 12.5)),
                              Text(permission.slug,
                                  style: TextStyle(fontSize: 10.5, color: theme.textTheme.bodySmall?.color)),
                            ]),
                          ),
                          for (final role in rolesToShow)
                            _cell(role, permission, module.module),
                        ]),
                    ],
                  ),
                );
              }),
            ),
            if (matrix.roles.length > 3)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  'مرّر أفقيًا لعرض باقي الأدوار (${matrix.roles.length} أدوار).',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _cell(AdminMatrixRole role, AdminMatrixPermission permission, String module) {
    final saving = _savingCells.contains('${role.id}:${permission.id}');
    final granted = _granted(role, permission.id);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
      child: Center(
        child: saving
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : Checkbox(
                value: granted,
                onChanged: role.locked ? null : (_) => _toggle(role, permission, module),
              ),
      ),
    );
  }
}
