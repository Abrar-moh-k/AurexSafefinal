import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/notifications/push_notification_service.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/widgets/app_async_state.dart';
import '../../../core/network/api_client.dart';
import '../models/account_model.dart';
import '../services/account_service.dart';

/// Device & session management.
///
/// Three distinct actions, exactly as the spec requires:
///  * sign out this device (locally only),
///  * sign out the other devices (server), keep this one,
///  * sign out everywhere (server + local) and go back to login.
class SessionsScreen extends StatefulWidget {
  const SessionsScreen({super.key, this.service});

  final AccountService? service;

  @override
  State<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends State<SessionsScreen> {
  late final AccountService _service = widget.service ?? AccountService();

  List<AccountSessionModel> _sessions = <AccountSessionModel>[];
  bool _loading = true;
  bool _busy = false;
  String? _error;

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
      final sessions = await _service.fetchSessions();
      if (!mounted) return;
      setState(() => _sessions = sessions);
    } catch (e) {
      if (mounted) setState(() => _error = _friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _revoke(AccountSessionModel session) async {
    setState(() => _busy = true);
    try {
      await _service.revokeSession(session.id);
      await _load();
    } catch (e) {
      if (!mounted) return;
      _snack(_friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _logoutOthers() async {
    final confirmed = await _confirm(
      title: AppLocalizations.translate('تسجيل الخروج من الأجهزة الأخرى'),
      body: AppLocalizations.translate('سيتم إنهاء جميع الجلسات الأخرى مع بقاء هذا الجهاز مسجلًا للدخول.'),
    );
    if (!confirmed) return;

    setState(() => _busy = true);
    try {
      await _service.logoutOthers();
      await _load();
      if (!mounted) return;
      _snack(AppLocalizations.translate('تم إنهاء الجلسات الأخرى.'));
    } catch (e) {
      if (!mounted) return;
      _snack(_friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _logoutEverywhere() async {
    final confirmed = await _confirm(
      title: AppLocalizations.translate('تسجيل الخروج من جميع الأجهزة'),
      body: AppLocalizations.translate('سيتم إبطال كل الجلسات بما فيها هذا الجهاز، وستحتاج لإعادة تسجيل الدخول.'),
    );
    if (!confirmed) return;

    setState(() => _busy = true);
    var serverLogoutFailed = false;
    try {
      // The server still needs the current token to revoke the push device.
      await PushNotificationService.instance.revokeCurrentDevice();
      await _service.logoutAll();
    } catch (_) {
      serverLogoutFailed = true;
    } finally {
      // Always sign out this device, even when the server was unreachable.
      await TokenStorage().clearToken();
    }
    if (!mounted) return;
    if (serverLogoutFailed) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('تم تسجيل الخروج من هذا الجهاز فقط؛ تعذر إنهاء الجلسات الأخرى.'),
      ));
    }
    Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  String _friendlyError(Object error) {
    if (error is ApiException) {
      if (error.isUnauthorized) return AppLocalizations.translate('انتهت الجلسة. سجّل الدخول من جديد.');
      return error.message;
    }
    return AppLocalizations.translate('تعذر تنفيذ العملية. تحقق من الاتصال.');
  }

  void _snack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message, style: const TextStyle(fontFamily: 'Cairo')),
          backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
        ),
      );
  }

  Future<bool> _confirm({required String title, required String body}) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(AppLocalizations.translate('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(AppLocalizations.translate('تأكيد'))),
        ],
      ),
    );
    return result == true;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.translate('الأجهزة والجلسات')),
        actions: [
          IconButton(onPressed: _loading || _busy ? null : _load, icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? AppLoadingState(message: AppLocalizations.translate('جارٍ تحميل الجلسات...'))
            : _error != null
                ? AppErrorState(message: _error!, onRetry: _load)
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
                    children: [
                      if (_sessions.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 26),
                          child: Column(
                            children: [
                              Icon(Icons.devices_other_rounded, size: 34, color: theme.colorScheme.onSurfaceVariant),
                              const SizedBox(height: 8),
                              Text(
                                AppLocalizations.translate('لا توجد جلسات نشطة أخرى.'),
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      for (final session in _sessions)
                        Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            leading: CircleAvatar(
                              backgroundColor: theme.colorScheme.primaryContainer,
                              child: Icon(
                                session.platform == 'web' ? Icons.language_rounded : Icons.smartphone_rounded,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                            title: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    session.deviceName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                ),
                                if (session.isCurrent) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme.tertiary.withOpacity(0.4),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      AppLocalizations.translate('هذا الجهاز'),
                                      style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            subtitle: Text(
                              '${session.platformLabel} • '
                              '${AppLocalizations.translate('آخر نشاط')}: ${_format(session.lastUsedAt ?? session.createdAt)}',
                              style: theme.textTheme.bodySmall,
                            ),
                            trailing: session.isCurrent
                                ? null
                                : IconButton(
                                    tooltip: AppLocalizations.translate('إنهاء الجلسة'),
                                    onPressed: _busy ? null : () => _revoke(session),
                                    icon: Icon(Icons.logout_rounded, color: theme.colorScheme.error),
                                  ),
                          ),
                        ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _logoutOthers,
                        icon: const Icon(Icons.devices_other_rounded),
                        label: Text(AppLocalizations.translate('تسجيل الخروج من الأجهزة الأخرى')),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _logoutEverywhere,
                        icon: const Icon(Icons.power_settings_new_rounded),
                        label: Text(AppLocalizations.translate('تسجيل الخروج من جميع الأجهزة')),
                        style: OutlinedButton.styleFrom(foregroundColor: theme.colorScheme.error),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        '${AppConstants.appName} • ${AppLocalizations.translate('إدارة الأمان')}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
      ),
    );
  }

  String _format(DateTime? date) {
    if (date == null) return '—';
    final local = date.toLocal();
    return '${local.year}/${local.month.toString().padLeft(2, '0')}/${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}
