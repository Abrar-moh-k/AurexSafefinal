import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../services/admin_workspace_service.dart';

/// Opens the permission-scoped global search.
///
/// [onOpenScreen] receives a navigation id (see [AdminNavRegistry]); the shell
/// resolves it to the real screen. Results the caller may not open are never
/// returned by the API in the first place.
Future<void> showAdminGlobalSearch(
  BuildContext context, {
  required ValueChanged<String> onOpenScreen,
}) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) => Directionality(
      textDirection: TextDirection.rtl,
      child: _GlobalSearchDialog(onOpenScreen: (String screen) {
        Navigator.of(dialogContext).pop();
        onOpenScreen(screen);
      }),
    ),
  );
}

class _GlobalSearchDialog extends StatefulWidget {
  const _GlobalSearchDialog({required this.onOpenScreen});

  final ValueChanged<String> onOpenScreen;

  @override
  State<_GlobalSearchDialog> createState() => _GlobalSearchDialogState();
}

class _GlobalSearchDialogState extends State<_GlobalSearchDialog> {
  final AdminWorkspaceService _service = AdminWorkspaceService();
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  Timer? _debounce;
  int _requestId = 0;
  bool _loading = false;
  String? _error;
  List<AdminSearchGroup> _groups = const <AdminSearchGroup>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _focusNode.requestFocus());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    if (value.trim().length < 2) {
      setState(() {
        _groups = const <AdminSearchGroup>[];
        _loading = false;
        _error = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 320), () => _run(value));
  }

  Future<void> _run(String query) async {
    final int requestId = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<AdminSearchGroup> groups = await _service.search(query);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _groups = groups;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _error = error.toString().replaceFirst('ApiException', '').trim();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    final Size size = MediaQuery.sizeOf(context);
    final double width = size.width < 720 ? size.width - 32 : 640;
    final double height = size.height < 620 ? size.height - 96 : 520;

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      backgroundColor: isDark ? theme.colorScheme.surfaceContainerHighest : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SizedBox(
        width: width,
        height: height,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.search_rounded, size: 22, color: Color(AppColors.brandBurgundy)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      focusNode: _focusNode,
                      textInputAction: TextInputAction.search,
                      onChanged: _onQueryChanged,
                      onSubmitted: _run,
                      decoration: const InputDecoration(
                        hintText: 'ابحث عن عميل، تاجر، طلب، منتج، شحنة، شكوى، نزاع…',
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  if (_loading)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  IconButton(
                    tooltip: 'إغلاق',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(child: _body(theme)),
          ],
        ),
      ),
    );
  }

  Widget _body(ThemeData theme) {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.wifi_off_rounded, size: 40, color: theme.colorScheme.error),
              const SizedBox(height: 12),
              Text('تعذر تنفيذ البحث: $_error', textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => _run(_controller.text),
                child: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      );
    }

    if (_controller.text.trim().length < 2) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'اكتب حرفين على الأقل. تُطبَّق صلاحياتك على النتائج،\nفلا تظهر إلا السجلات التي تستطيع فتحها.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13),
          ),
        ),
      );
    }

    if (!_loading && _groups.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('لا نتائج مطابقة أو لا تملك صلاحية عرضها.', textAlign: TextAlign.center),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: <Widget>[
        for (final AdminSearchGroup group in _groups) ...<Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 4),
            child: Text(
              group.label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          for (final AdminSearchResult result in group.items)
            ListTile(
              dense: true,
              leading: const Icon(Icons.arrow_back_ios_new_rounded, size: 14),
              title: Text(result.title, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                '${result.reference}${result.subtitle.isEmpty ? '' : ' · ${result.subtitle}'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: _statusChip(theme, result.status),
              onTap: () => widget.onOpenScreen(result.screen),
            ),
        ],
      ],
    );
  }

  Widget _statusChip(ThemeData theme, String status) {
    if (status.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withOpacity(0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status,
        style: TextStyle(fontSize: 11, color: theme.colorScheme.primary, fontWeight: FontWeight.w700),
      ),
    );
  }
}
