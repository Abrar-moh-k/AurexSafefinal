import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/notifications/push_notification_service.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_theme_controller.dart';
import '../../../core/widgets/app_async_state.dart';
import '../../auth/services/auth_service.dart';
import '../controllers/settings_controller.dart';
import '../models/account_model.dart';
import 'legal_screen.dart';
import 'sessions_screen.dart';

/// Single, canonical settings screen for the customer app.
///
/// Every row is wired to a real action: appearance and font size are applied
/// immediately *and* persisted on the server, notification switches hit
/// `PUT customer/settings`, sessions open the device manager, and the legal
/// entries open the real privacy/terms screens (there is no placeholder
/// "licence" page in this app).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.controller});

  final SettingsController? controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final SettingsController _controller;
  late final bool _ownsController;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? SettingsController();
    _ownsController = widget.controller == null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load());
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: Text(AppLocalizations.translate('الإعدادات')),
          actions: [
            IconButton(
              onPressed: _controller.isLoading ? null : _controller.load,
              tooltip: AppLocalizations.translate('تحديث'),
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: SafeArea(child: _body(context)),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_controller.isLoading && _controller.settings == null) {
      return AppLoadingState(message: AppLocalizations.translate('جارٍ تحميل الإعدادات...'));
    }
    if (_controller.settings == null) {
      return AppErrorState(
        message: _controller.errorMessage ?? AppLocalizations.translate('تعذر تحميل الإعدادات.'),
        onRetry: _controller.load,
      );
    }

    final settings = _controller.settings!;

    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontal = constraints.maxWidth < 600 ? 16.0 : 26.0;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: ListView(
              padding: EdgeInsets.fromLTRB(horizontal, 14, horizontal, 32),
              children: [
                _SectionTitle(title: AppLocalizations.translate('المظهر'), icon: Icons.palette_outlined),
                _Group(children: [
                  _Tile(
                    icon: Icons.dark_mode_outlined,
                    title: AppLocalizations.translate('مظهر التطبيق'),
                    subtitle: switch (settings.theme) {
                      'dark' => AppLocalizations.translate('داكن'),
                      'system' => AppLocalizations.translate('تلقائي حسب إعدادات الجهاز'),
                      _ => AppLocalizations.translate('فاتح'),
                    },
                    onTap: _busy ? null : () => _chooseTheme(settings),
                  ),
                  _Tile(
                    icon: Icons.text_fields,
                    title: AppLocalizations.translate('حجم الخط'),
                    subtitle: _fontSizeLabel(settings.fontSize),
                    onTap: _busy ? null : () => _chooseFontSize(settings),
                  ),
                  _Tile(
                    icon: Icons.language_rounded,
                    title: AppLocalizations.translate('لغة التطبيق'),
                    subtitle: settings.language == 'ar'
                        ? AppLocalizations.translate('العربية')
                        : AppLocalizations.translateEnglish('English'),
                    onTap: _busy ? null : () => _chooseLanguage(settings),
                  ),
                ]),
                const SizedBox(height: 18),
                _SectionTitle(title: AppLocalizations.translate('الإشعارات'), icon: Icons.notifications_none_rounded),
                _Group(children: [
                  _SwitchTile(
                    title: AppLocalizations.translate('تفعيل الإشعارات'),
                    subtitle: AppLocalizations.translate('التحكم الكامل في وصول إشعارات الحساب'),
                    icon: Icons.notifications_active_outlined,
                    value: settings.notificationsEnabled,
                    onChanged: (value) => _update(settings.copyWith(notificationsEnabled: value)),
                  ),
                  _SwitchTile(
                    title: AppLocalizations.translate('إشعارات الطلبات'),
                    subtitle: AppLocalizations.translate('تحديثات حالة طلبات المنتجات'),
                    icon: Icons.shopping_bag_outlined,
                    value: settings.notificationOrders,
                    onChanged: settings.notificationsEnabled
                        ? (value) => _update(settings.copyWith(notificationOrders: value))
                        : null,
                  ),
                  _SwitchTile(
                    title: AppLocalizations.translate('إشعارات الخدمات'),
                    subtitle: AppLocalizations.translate('تحديثات طلبات الخدمات والمواعيد'),
                    icon: Icons.handyman_outlined,
                    value: settings.notificationServices,
                    onChanged: settings.notificationsEnabled
                        ? (value) => _update(settings.copyWith(notificationServices: value))
                        : null,
                  ),
                  _SwitchTile(
                    title: AppLocalizations.translate('إشعارات المحادثات'),
                    subtitle: AppLocalizations.translate('رسائل التجار والدعم'),
                    icon: Icons.chat_bubble_outline_rounded,
                    value: settings.notificationChat,
                    onChanged: settings.notificationsEnabled
                        ? (value) => _update(settings.copyWith(notificationChat: value))
                        : null,
                  ),
                  _SwitchTile(
                    title: AppLocalizations.translate('العروض والخصومات'),
                    subtitle: AppLocalizations.translate('رسائل تسويقية وعروض جديدة'),
                    icon: Icons.campaign_outlined,
                    value: settings.notificationOffers,
                    onChanged: settings.notificationsEnabled
                        ? (value) => _update(settings.copyWith(notificationOffers: value))
                        : null,
                  ),
                ]),
                const SizedBox(height: 18),
                _SectionTitle(title: AppLocalizations.translate('الحساب والأمان'), icon: Icons.verified_user_outlined),
                _Group(children: [
                  _Tile(
                    icon: Icons.person_outline,
                    title: AppLocalizations.translate('تعديل البيانات'),
                    subtitle: AppLocalizations.translate('الاسم والصورة والبريد والهاتف'),
                    onTap: () => Navigator.of(context).pushNamed(AppRoutes.profile),
                  ),
                  _Tile(
                    icon: Icons.lock_reset_rounded,
                    title: AppLocalizations.translate('تغيير كلمة المرور'),
                    subtitle: AppLocalizations.translate('سيتم إنهاء الجلسات الأخرى'),
                    onTap: _busy ? null : () => _changePassword(context),
                  ),
                  _Tile(
                    icon: Icons.devices_outlined,
                    title: AppLocalizations.translate('الأجهزة والجلسات'),
                    subtitle: AppLocalizations.translate('عرض وإنهاء الجلسات النشطة'),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const SessionsScreen()),
                    ),
                  ),
                  _Tile(
                    icon: Icons.logout_rounded,
                    title: AppLocalizations.translate('تسجيل الخروج من جميع الأجهزة'),
                    subtitle: AppLocalizations.translate('إنهاء كل الجلسات وإعادة تسجيل الدخول'),
                    danger: true,
                    onTap: _busy ? null : () => _logoutAll(context),
                  ),
                  _Tile(
                    icon: Icons.delete_outline_rounded,
                    title: AppLocalizations.translate('حذف الحساب'),
                    subtitle: AppLocalizations.translate('حذف نهائي بعد تأكيد كلمة المرور'),
                    danger: true,
                    onTap: _busy ? null : () => _deleteAccount(context),
                  ),
                ]),
                const SizedBox(height: 18),
                _SectionTitle(title: AppLocalizations.translate('الدعم والمعلومات'), icon: Icons.support_agent_rounded),
                _Group(children: [
                  _Tile(
                    icon: Icons.report_problem_outlined,
                    title: AppLocalizations.translate('الشكاوى'),
                    subtitle: AppLocalizations.translate('تقديم ومتابعة الشكاوى'),
                    onTap: () => Navigator.of(context).pushNamed(AppRoutes.complaint),
                  ),
                  _Tile(
                    icon: Icons.auto_awesome_outlined,
                    title: AppLocalizations.translate('المساعد الذكي'),
                    subtitle: AppLocalizations.translate('مساعدة فورية في اختيار المنتجات والخدمات'),
                    onTap: () => Navigator.of(context).pushNamed(AppRoutes.chatbot),
                  ),
                  _Tile(
                    icon: Icons.privacy_tip_outlined,
                    title: AppLocalizations.translate('سياسة الخصوصية'),
                    subtitle: AppLocalizations.translate('البيانات التي نجمعها وكيف نستخدمها'),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const LegalScreen(document: LegalDocument.privacy)),
                    ),
                  ),
                  _Tile(
                    icon: Icons.description_outlined,
                    title: AppLocalizations.translate('شروط الاستخدام'),
                    subtitle: AppLocalizations.translate('حقوق والتزامات الأطراف'),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const LegalScreen(document: LegalDocument.terms)),
                    ),
                  ),
                  _Tile(
                    icon: Icons.info_outline,
                    title: AppLocalizations.translate('معلومات التطبيق'),
                    subtitle: '${AppConstants.appName} · ${AppLocalizations.translate('الإصدار')} 1.0.0',
                    onTap: () => _showAbout(context),
                  ),
                ]),
                const SizedBox(height: 16),
                Text(
                  '${AppConstants.appName} • ${AppLocalizations.translate('جميع الحقوق محفوظة')}',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'Cairo', fontSize: 11, color: context.appTextSecondary),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _fontSizeLabel(String value) => switch (value) {
        'small' => AppLocalizations.translate('صغير'),
        'large' => AppLocalizations.translate('كبير'),
        'xlarge' => AppLocalizations.translate('كبير جدًا'),
        _ => AppLocalizations.translate('افتراضي'),
      };

  Future<void> _update(UserSettingsModel next) async {
    setState(() => _busy = true);
    await _controller.update(next);
    if (!mounted) return;
    setState(() => _busy = false);
    if (_controller.errorMessage != null) {
      _snack(_controller.errorMessage!, isError: true);
    } else {
      // A notification switch only takes effect on the server if the device is
      // still registered; re-register so the toggle is actionable.
      if (next.notificationsEnabled) {
        await PushNotificationService.instance.registerForCurrentUser();
      }
      if (mounted) _snack(AppLocalizations.translate('تم حفظ الإعدادات.'));
    }
  }

  Future<void> _chooseTheme(UserSettingsModel settings) async {
    final selected = await _showChoiceSheet<String>(
      title: AppLocalizations.translate('مظهر التطبيق'),
      current: settings.theme,
      options: const {
        'light': ('فاتح', Icons.light_mode_outlined),
        'dark': ('داكن', Icons.dark_mode_outlined),
        'system': ('تلقائي حسب الجهاز', Icons.settings_brightness_outlined),
      },
    );
    if (selected == null || selected == settings.theme) return;

    // Applied instantly (the controller notifies MaterialApp), then persisted.
    AppThemeController.instance.setTheme(selected);
    await _update(settings.copyWith(theme: selected));
  }

  Future<void> _chooseFontSize(UserSettingsModel settings) async {
    final selected = await _showChoiceSheet<String>(
      title: AppLocalizations.translate('حجم الخط'),
      current: settings.fontSize,
      options: const {
        'small': ('صغير', Icons.remove_rounded),
        'default': ('افتراضي', Icons.text_fields),
        'large': ('كبير', Icons.add_rounded),
        'xlarge': ('كبير جدًا', Icons.format_size),
      },
      previewScale: true,
    );
    if (selected == null || selected == settings.fontSize) return;

    AppThemeController.instance.setFontSize(selected);
    await _update(settings.copyWith(fontSize: selected));
  }

  Future<void> _chooseLanguage(UserSettingsModel settings) async {
    final selected = await _showChoiceSheet<String>(
      title: AppLocalizations.translate('لغة التطبيق'),
      current: settings.language,
      options: const {
        'ar': ('العربية', Icons.translate_rounded),
        'en': ('English', Icons.language_rounded),
      },
    );
    if (selected == null || selected == settings.language) return;
    await _update(settings.copyWith(language: selected));
  }

  Future<T?> _showChoiceSheet<T>({
    required String title,
    required String current,
    required Map<String, (String, IconData)> options,
    bool previewScale = false,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w800, fontSize: 16, color: context.appTextPrimary),
                ),
              ),
              for (final entry in options.entries)
                RadioListTile<String>(
                  value: entry.key,
                  groupValue: current,
                  onChanged: (value) => Navigator.pop(sheetContext, value),
                  title: Text(
                    AppLocalizations.translate(entry.value.$1),
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: previewScale ? 14 * AppTheme.fontScaleFor(entry.key) : 14,
                      color: context.appTextPrimary,
                    ),
                  ),
                  secondary: Icon(entry.value.$2, color: context.appPrimary, size: 20),
                  contentPadding: EdgeInsets.zero,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _changePassword(BuildContext context) async {
    final current = TextEditingController();
    final next = TextEditingController();
    final confirmation = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppLocalizations.translate('تغيير كلمة المرور')),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: current,
                  obscureText: true,
                  decoration: InputDecoration(labelText: AppLocalizations.translate('كلمة المرور الحالية')),
                  validator: (value) => (value ?? '').isEmpty ? AppLocalizations.translate('مطلوبة') : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: next,
                  obscureText: true,
                  decoration: InputDecoration(labelText: AppLocalizations.translate('كلمة المرور الجديدة')),
                  validator: (value) => (value ?? '').length < 8
                      ? AppLocalizations.translate('٨ أحرف على الأقل')
                      : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: confirmation,
                  obscureText: true,
                  decoration: InputDecoration(labelText: AppLocalizations.translate('تأكيد كلمة المرور')),
                  validator: (value) =>
                      value != next.text ? AppLocalizations.translate('كلمتا المرور غير متطابقتين') : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(AppLocalizations.translate('إلغاء'))),
          FilledButton(
            onPressed: () async {
              if (formKey.currentState?.validate() != true) return;
              final ok = await _controller.changePassword(
                current: current.text,
                next: next.text,
                confirmation: confirmation.text,
              );
              if (!ok && dialogContext.mounted) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  SnackBar(content: Text(_controller.errorMessage ?? AppLocalizations.translate('تعذر تغيير كلمة المرور.'))),
                );
                return;
              }
              if (dialogContext.mounted) Navigator.pop(dialogContext, ok);
            },
            child: Text(AppLocalizations.translate('حفظ')),
          ),
        ],
      ),
    );

    current.dispose();
    next.dispose();
    confirmation.dispose();

    if (!mounted || result != true) return;

    // The password changed and every other session was revoked server-side.
    // Sign this device out too so the new password is required everywhere.
    await PushNotificationService.instance.revokeCurrentDevice();
    await AuthService().logout();
    if (!mounted) return;
    _snack(AppLocalizations.translate('تم تغيير كلمة المرور. سجّل الدخول من جديد.'));
    Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  Future<void> _logoutAll(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppLocalizations.translate('تسجيل الخروج من جميع الأجهزة')),
        content: Text(
          AppLocalizations.translate('سيتم إبطال كل الجلسات بما فيها هذا الجهاز، وستحتاج لإعادة تسجيل الدخول.'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(AppLocalizations.translate('إلغاء'))),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: context.appDanger),
            child: Text(AppLocalizations.translate('تأكيد')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _busy = true);
    final ok = await _controller.logoutAll();
    if (!mounted) return;
    setState(() => _busy = false);

    if (!ok) {
      _snack(_controller.errorMessage ?? AppLocalizations.translate('تعذر تنفيذ العملية.'), isError: true);
      return;
    }

    await PushNotificationService.instance.revokeCurrentDevice();
    await AuthService().logout();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final password = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppLocalizations.translate('حذف الحساب نهائيًا')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.translate(
                'سيتم حذف حسابك وبياناته الشخصية. لا يمكن التراجع عن هذه العملية.',
              ),
              style: TextStyle(fontFamily: 'Cairo', fontSize: 12.5, height: 1.6, color: context.appTextSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: password,
              obscureText: true,
              decoration: InputDecoration(labelText: AppLocalizations.translate('كلمة المرور للتأكيد')),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(AppLocalizations.translate('إلغاء'))),
          FilledButton(
            onPressed: () async {
              final ok = await _controller.deleteAccount(password.text);
              if (dialogContext.mounted) Navigator.pop(dialogContext, ok);
            },
            style: FilledButton.styleFrom(backgroundColor: context.appDanger),
            child: Text(AppLocalizations.translate('حذف الحساب')),
          ),
        ],
      ),
    );

    password.dispose();

    if (!mounted || confirmed != true) return;
    await PushNotificationService.instance.revokeCurrentDevice();
    await AuthService().logout();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  void _showAbout(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: AppConstants.appName,
      applicationVersion: '1.0.0',
      applicationLegalese: AppLocalizations.translate('منصة للمنتجات والخدمات التقنية والأمن والسلامة.'),
      children: [
        Text(
          AppLocalizations.translate(
            'تطبيق العميل: التسوق، طلب الخدمات الميدانية، المحادثات، والمساعد الذكي.',
          ),
          style: TextStyle(fontFamily: 'Cairo', fontSize: 12.5, height: 1.6, color: context.appTextSecondary),
        ),
      ],
    );
  }

  void _snack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message, style: const TextStyle(fontFamily: 'Cairo')),
          backgroundColor: isError ? context.appDanger : null,
        ),
      );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 2),
        child: Row(
          children: [
            Icon(icon, color: context.appPrimary, size: 19),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                title,
                style: TextStyle(fontFamily: 'Cairo', fontSize: 15, fontWeight: FontWeight.w800, color: context.appTextPrimary),
              ),
            ),
          ],
        ),
      );
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
        child: Column(
          children: [
            for (var index = 0; index < children.length; index++) ...[
              children[index],
              if (index != children.length - 1) Divider(height: 1, color: context.appBorder),
            ],
          ],
        ),
      );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? context.appDanger : context.appPrimary;
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      leading: CircleAvatar(
        backgroundColor: color.withOpacity(0.12),
        child: Icon(icon, color: color, size: 19),
      ),
      title: Text(
        title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontWeight: FontWeight.w700,
          fontSize: 13.5,
          color: danger ? color : context.appTextPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontFamily: 'Cairo', fontSize: 11, color: context.appTextSecondary),
      ),
      trailing: Icon(
        Directionality.of(context) == TextDirection.rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
        color: context.appTextSecondary,
        size: 20,
      ),
    );
  }
}

class _SwitchTile extends StatelessWidget {
  const _SwitchTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
        value: value,
        onChanged: onChanged,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        title: Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700, fontSize: 13.5, color: context.appTextPrimary),
        ),
        subtitle: Text(
          subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontFamily: 'Cairo', fontSize: 11, color: context.appTextSecondary),
        ),
        secondary: Icon(icon, color: context.appPrimary, size: 20),
      );
}
