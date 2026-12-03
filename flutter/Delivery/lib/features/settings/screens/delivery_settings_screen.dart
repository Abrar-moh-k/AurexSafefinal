import 'package:flutter/material.dart';

import '../../../core/preferences/app_preferences.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../services/delivery_service.dart';

class DeliverySettingsScreen extends StatefulWidget {
  const DeliverySettingsScreen({
    super.key,
    required this.service,
    required this.onLoggedOut,
  });

  final DeliveryService service;
  final VoidCallback onLoggedOut;

  @override
  State<DeliverySettingsScreen> createState() => _DeliverySettingsScreenState();
}

class _DeliverySettingsScreenState extends State<DeliverySettingsScreen> {
  bool _busy = false;
  bool _notifications = AppPreferences.instance.notificationsEnabled;

  Future<void> _logout() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.service.logout();
      if (mounted) widget.onLoggedOut();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _logoutEverywhere() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تسجيل الخروج من جميع الأجهزة'),
        content: const Text(
            'سيتم إنهاء كل الجلسات على كل الأجهزة بما فيها هذا الجهاز، وستحتاج لتسجيل الدخول مجددًا.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: AppTheme.danger,
                foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _busy = true);
    try {
      await widget.service.logoutAllDevices();
      if (mounted) widget.onLoggedOut();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _requestAccountClosure() async {
    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('طلب إغلاق حساب المندوب'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
                'سيتم إرسال طلب مراجعة مالية وقانونية لإغلاق حسابك وتسوية أي مستحقات معلقة.'),
            const SizedBox(height: AppTheme.s12),
            TextField(
              controller: reasonCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'سبب إغلاق الحساب',
                hintText: 'اكتب السبب بإيجاز (5 أحرف على الأقل)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: AppTheme.danger,
                foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('إرسال الطلب'),
          ),
        ],
      ),
    );
    final reason = reasonCtrl.text.trim();
    reasonCtrl.dispose();
    if (confirmed != true || !mounted) return;
    if (reason.length < 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى كتابة سبب واضح لا يقل عن 5 أحرف.')),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final msg = await widget.service.requestAccountClosure(reason);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showLegal({required bool privacy}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.95,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(
              AppTheme.s20, AppTheme.s16, AppTheme.s20, AppTheme.s32),
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: AppPalette.border(context),
                    borderRadius: BorderRadius.circular(8)),
              ),
            ),
            const SizedBox(height: AppTheme.s16),
            Text(
              privacy ? 'سياسة الخصوصية' : 'شروط الاستخدام',
              style: AppTheme.sectionTitle
                  .copyWith(color: AppPalette.textPrimary(context)),
            ),
            const SizedBox(height: AppTheme.s12),
            Text(
              privacy
                  ? 'نجمع البيانات اللازمة لتشغيل خدمة التوصيل فقط: بيانات الحساب، بيانات المركبة والوثائق القانونية، '
                      'الموقع أثناء المناوبة لتحديد مسار التوصيل، وسجلات المهام والأرباح. لا نشارك بياناتك مع أي طرف '
                      'ثالث لأغراض تسويقية، ولا نستخدم موقعك خارج أوقات المناوبة. يمكنك طلب نسخة من بياناتك أو حذف '
                      'حسابك عبر الدعم، مع الاحتفاظ بالسجلات المالية للمدة التي يفرضها القانون.'
                  : 'بصفتك مندوبًا في AurexSafe فأنت ملتزم بالحفاظ على سرية بيانات العملاء، وتقديم الوثائق الصحيحة '
                      'والسارية، وتنفيذ التوصيلات وفق الحالة التي تظهر في التطبيق فقط، وعدم تحصيل أي مبالغ إضافية من '
                      'العملاء خارج ما هو موثق. أي تلاعب بحالة التوصيلة أو الأرباح يؤدي إلى إيقاف الحساب ومراجعة '
                      'المستحقات المالية.',
              style: AppTheme.body
                  .copyWith(color: AppPalette.textMuted(context), height: 1.7),
            ),
            const SizedBox(height: AppTheme.s16),
            Text(
              'آخر تحديث: 2026-11-22',
              style: AppTheme.caption
                  .copyWith(color: AppPalette.textMuted(context)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prefs = AppPreferences.instance;
    return AppScaffold(
      title: 'الإعدادات',
      child: ListView(
        children: [
          const SectionHeader(title: 'المظهر'),
          AppCard(
            child: Column(
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                        value: 'light',
                        label: Text('فاتح'),
                        icon: Icon(Icons.light_mode_outlined, size: 16)),
                    ButtonSegment(
                        value: 'dark',
                        label: Text('داكن'),
                        icon: Icon(Icons.dark_mode_outlined, size: 16)),
                    ButtonSegment(
                        value: 'system',
                        label: Text('تلقائي'),
                        icon: Icon(Icons.phone_android_rounded, size: 16)),
                  ],
                  selected: <String>{prefs.themePreference},
                  onSelectionChanged: (value) => prefs.setTheme(value.first),
                ),
                const SizedBox(height: AppTheme.s16),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    'حجم الخط',
                    style: AppTheme.caption.copyWith(
                        color: AppPalette.textMuted(context),
                        fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: AppTheme.s8),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'small', label: Text('صغير')),
                    ButtonSegment(value: 'default', label: Text('افتراضي')),
                    ButtonSegment(value: 'large', label: Text('كبير')),
                    ButtonSegment(value: 'xlarge', label: Text('أكبر')),
                  ],
                  selected: <String>{prefs.fontSize},
                  onSelectionChanged: (value) => prefs.setFontSize(value.first),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTheme.s20),
          const SectionHeader(title: 'الإشعارات'),
          AppCard(
            padding: EdgeInsets.zero,
            child: SwitchListTile(
              value: _notifications,
              onChanged: (value) async {
                setState(() => _notifications = value);
                await prefs.setNotificationsEnabled(value);
              },
              title: Text('إشعارات التوصيل',
                  style: AppTheme.cardTitle
                      .copyWith(color: AppPalette.textPrimary(context))),
              subtitle: Text(
                'تنبيهات المهام الجديدة وتحديثات الحالة والوثائق',
                style: AppTheme.caption
                    .copyWith(color: AppPalette.textMuted(context)),
              ),
            ),
          ),
          const SizedBox(height: AppTheme.s20),
          const SectionHeader(title: 'الحساب والأمان'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.lock_outline_rounded),
                  title: Text('تغيير كلمة المرور',
                      style: AppTheme.cardTitle
                          .copyWith(color: AppPalette.textPrimary(context))),
                  trailing: const Icon(Icons.chevron_left_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) =>
                            _ChangePasswordScreen(service: widget.service)),
                  ),
                ),
                Divider(height: 1, color: AppPalette.border(context)),
                ListTile(
                  leading: const Icon(Icons.devices_other_rounded),
                  title: Text('تسجيل الخروج من الأجهزة الأخرى',
                      style: AppTheme.cardTitle
                          .copyWith(color: AppPalette.textPrimary(context))),
                  trailing: const Icon(Icons.chevron_left_rounded),
                  onTap: _logoutEverywhere,
                ),
                Divider(height: 1, color: AppPalette.border(context)),
                ListTile(
                  leading: const Icon(Icons.gavel_rounded),
                  title: Text('شروط الاستخدام',
                      style: AppTheme.cardTitle
                          .copyWith(color: AppPalette.textPrimary(context))),
                  trailing: const Icon(Icons.chevron_left_rounded),
                  onTap: () => _showLegal(privacy: false),
                ),
                Divider(height: 1, color: AppPalette.border(context)),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: Text('سياسة الخصوصية',
                      style: AppTheme.cardTitle
                          .copyWith(color: AppPalette.textPrimary(context))),
                  trailing: const Icon(Icons.chevron_left_rounded),
                  onTap: () => _showLegal(privacy: true),
                ),
                Divider(height: 1, color: AppPalette.border(context)),
                ListTile(
                  leading: const Icon(Icons.delete_outline_rounded,
                      color: AppTheme.danger),
                  title: Text(
                    'طلب إغلاق الحساب وتسوية المستحقات',
                    style: AppTheme.cardTitle.copyWith(color: AppTheme.danger),
                  ),
                  trailing: const Icon(Icons.chevron_left_rounded),
                  onTap: _requestAccountClosure,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTheme.s20),
          AppCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              onTap: _busy ? null : _logout,
              leading: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.logout_rounded, color: AppTheme.danger),
              title: Text(
                _busy ? 'جارٍ تسجيل الخروج...' : 'تسجيل الخروج',
                style: AppTheme.cardTitle.copyWith(
                    color: AppTheme.danger, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: AppTheme.s24),
          Center(
            child: Text(
              'AurexSafe Delivery • الإصدار 1.0.0',
              style: AppTheme.caption
                  .copyWith(color: AppPalette.textMuted(context)),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChangePasswordScreen extends StatefulWidget {
  const _ChangePasswordScreen({required this.service});

  final DeliveryService service;

  @override
  State<_ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<_ChangePasswordScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _error = null;
      _saving = true;
    });
    try {
      await widget.service.changePassword(
        currentPassword: _current.text,
        newPassword: _next.text,
        confirmation: _confirm.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('تم تغيير كلمة المرور وإنهاء الجلسات الأخرى.')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'تغيير كلمة المرور',
      child: AppFormBody(
        footer: FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('حفظ كلمة المرور'),
        ),
        children: [
          LabeledField(
            label: 'كلمة المرور الحالية',
            required: true,
            child: TextField(
              controller: _current,
              obscureText: true,
              decoration: const InputDecoration(hintText: '••••••••'),
            ),
          ),
          const SizedBox(height: AppTheme.s12),
          LabeledField(
            label: 'كلمة المرور الجديدة',
            required: true,
            helper: '8 أحرف على الأقل',
            child: TextField(
              controller: _next,
              obscureText: true,
              decoration: const InputDecoration(hintText: '••••••••'),
            ),
          ),
          const SizedBox(height: AppTheme.s12),
          LabeledField(
            label: 'تأكيد كلمة المرور',
            required: true,
            child: TextField(
              controller: _confirm,
              obscureText: true,
              decoration: const InputDecoration(hintText: '••••••••'),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: AppTheme.s12),
            Text(_error!,
                style: AppTheme.secondary.copyWith(color: AppTheme.danger)),
          ],
        ],
      ),
    );
  }
}
