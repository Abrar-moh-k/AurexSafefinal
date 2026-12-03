import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/notifications/push_notification_service.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/services/auth_service.dart';
import '../../home/widgets/customer_bottom_navigation.dart';
import '../controllers/profile_controller.dart';
import '../models/account_model.dart';
import '../services/account_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.controller});

  final ProfileController? controller;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final ProfileController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? ProfileController();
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
          title: Text(AppLocalizations.translate('حسابي')),
          actions: [
            IconButton(
              onPressed: _controller.profile == null ? null : () => _editName(context),
              tooltip: AppLocalizations.translate('تعديل الاسم'),
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              onPressed: () => Navigator.of(context).pushNamed(AppRoutes.settings),
              tooltip: AppLocalizations.translate('الإعدادات'),
              icon: const Icon(Icons.settings_outlined),
            ),
          ],
        ),
        body: SafeArea(child: _body(context)),
        bottomNavigationBar: const CustomerBottomNavigation(currentIndex: 4),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_controller.isLoading && _controller.profile == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final profile = _controller.profile;
    if (profile == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.person_outline, size: 40, color: context.appTextSecondary),
              const SizedBox(height: 12),
              Text(
                _controller.errorMessage ?? AppLocalizations.translate('تعذر تحميل الحساب.'),
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Cairo', color: context.appTextSecondary),
              ),
              const SizedBox(height: 14),
              OutlinedButton(onPressed: _controller.load, child: Text(AppLocalizations.translate('إعادة المحاولة'))),
            ],
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontal = constraints.maxWidth < 600 ? 16.0 : 26.0;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: ListView(
              padding: EdgeInsets.fromLTRB(horizontal, 14, horizontal, 28),
              children: [
                _ProfileCard(
                  profile: profile,
                  onImage: _controller.isSaving ? null : _controller.pickImage,
                  onChangeEmail: () => _changeContact(context, channel: 'email'),
                  onChangePhone: () => _changeContact(context, channel: 'phone'),
                ),
                const SizedBox(height: 18),
                _SectionTitle(text: AppLocalizations.translate('ملخص حسابي')),
                const SizedBox(height: 10),
                _Stats(stats: profile.stats),
                const SizedBox(height: 20),
                _SectionTitle(text: AppLocalizations.translate('طلباتي')),
                const SizedBox(height: 8),
                _MenuGroup(children: [
                  _Option(
                    icon: Icons.shopping_bag_outlined,
                    title: AppLocalizations.translate('طلبات المنتجات'),
                    subtitle: AppLocalizations.translate('متابعة طلبات المنتجات وتتبعها'),
                    onTap: () => Navigator.of(context).pushNamed(AppRoutes.myOrders),
                  ),
                  _Option(
                    icon: Icons.handyman_outlined,
                    title: AppLocalizations.translate('طلبات الخدمات'),
                    subtitle: AppLocalizations.translate('متابعة طلبات الخدمات والمواعيد'),
                    onTap: () => Navigator.of(context).pushNamed(AppRoutes.myServiceRequests),
                  ),
                  _Option(
                    icon: Icons.favorite_outline,
                    title: AppLocalizations.translate('المفضلة'),
                    subtitle: AppLocalizations.translate('المنتجات والخدمات المحفوظة'),
                    onTap: () => Navigator.of(context).pushNamed(AppRoutes.favorites),
                  ),
                  _Option(
                    icon: Icons.location_on_outlined,
                    title: AppLocalizations.translate('عناويني'),
                    subtitle: AppLocalizations.translate('إدارة عناوين الشحن والتوصيل'),
                    onTap: () => Navigator.of(context).pushNamed(AppRoutes.addresses),
                  ),
                ]),
                const SizedBox(height: 16),
                _SectionTitle(text: AppLocalizations.translate('التواصل والدعم')),
                const SizedBox(height: 8),
                _MenuGroup(children: [
                  _Option(
                    icon: Icons.chat_bubble_outline,
                    title: AppLocalizations.translate('المحادثات'),
                    subtitle: AppLocalizations.translate('جميع محادثاتك مع التجار'),
                    onTap: () => Navigator.of(context).pushNamed(AppRoutes.chat),
                  ),
                  _Option(
                    icon: Icons.auto_awesome_outlined,
                    title: AppLocalizations.translate('المساعد الذكي'),
                    subtitle: AppLocalizations.translate('استفسر عن المنتجات والطلبات فوريًا'),
                    onTap: () => Navigator.of(context).pushNamed(AppRoutes.chatbot),
                  ),
                  _Option(
                    icon: Icons.report_problem_outlined,
                    title: AppLocalizations.translate('الشكاوى'),
                    subtitle: AppLocalizations.translate('تقديم ومتابعة الشكاوى'),
                    onTap: () => Navigator.of(context).pushNamed(AppRoutes.complaint),
                  ),
                  _Option(
                    icon: Icons.notifications_outlined,
                    title: AppLocalizations.translate('الإشعارات'),
                    subtitle: AppLocalizations.translate('تنبيهات وتحديثات حسابك'),
                    badge: profile.stats.unreadNotifications,
                    onTap: () => Navigator.of(context).pushNamed(AppRoutes.notifications),
                  ),
                ]),
                const SizedBox(height: 16),
                _SectionTitle(text: AppLocalizations.translate('الحساب')),
                const SizedBox(height: 8),
                _MenuGroup(children: [
                  _Option(
                    icon: Icons.devices_outlined,
                    title: AppLocalizations.translate('الأجهزة والجلسات'),
                    subtitle: AppLocalizations.translate('إدارة الأجهزة المسجل الدخول منها'),
                    onTap: () => Navigator.of(context).pushNamed(AppRoutes.settings),
                  ),
                  _Option(
                    icon: Icons.settings_outlined,
                    title: AppLocalizations.translate('الإعدادات'),
                    subtitle: AppLocalizations.translate('المظهر واللغة والإشعارات'),
                    onTap: () => Navigator.of(context).pushNamed(AppRoutes.settings),
                  ),
                  _Option(
                    icon: Icons.info_outline,
                    title: AppLocalizations.translate('حول التطبيق'),
                    subtitle: AppConstants.appName,
                    onTap: () => _about(context),
                  ),
                ]),
                const SizedBox(height: 18),
                OutlinedButton.icon(
                  onPressed: () => _logout(context),
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: Text(AppLocalizations.translate('تسجيل الخروج')),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.appDanger,
                    side: BorderSide(color: context.appDanger),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _editName(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(20, 8, 20, MediaQuery.of(sheetContext).viewInsets.bottom + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              AppLocalizations.translate('تعديل الاسم'),
              style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w800, fontSize: 17, color: context.appTextPrimary),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _controller.nameController,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: AppLocalizations.translate('الاسم الكامل'),
                prefixIcon: const Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              AppLocalizations.translate(
                'تغيير البريد الإلكتروني أو رقم الهاتف يتطلب تأكيد الملكية برمز تحقق من صفحة الحساب.',
              ),
              style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5, height: 1.6, color: context.appTextSecondary),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () async {
                final ok = await _controller.saveProfile();
                if (sheetContext.mounted) Navigator.pop(sheetContext, ok);
              },
              child: Text(AppLocalizations.translate('حفظ')),
            ),
          ],
        ),
      ),
    );

    if (!mounted) return;
    if (saved == true) {
      messenger.showSnackBar(
        SnackBar(content: Text(AppLocalizations.translate('تم تحديث الاسم.'), style: const TextStyle(fontFamily: 'Cairo'))),
      );
    } else if (saved == false && _controller.errorMessage != null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(_controller.errorMessage!, style: const TextStyle(fontFamily: 'Cairo')),
          backgroundColor: context.appDanger,
        ),
      );
    }
  }

  Future<void> _changeContact(BuildContext context, {required String channel}) async {
    final isEmail = channel == 'email';
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _ContactChangeSheet(
        controller: _controller,
        channel: channel,
        title: isEmail
            ? AppLocalizations.translate('تغيير البريد الإلكتروني')
            : AppLocalizations.translate('تغيير رقم الهاتف'),
        currentValue: isEmail ? _controller.emailController.text : _controller.phoneController.text,
      ),
    );

    if (!mounted || result == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result, style: const TextStyle(fontFamily: 'Cairo'))),
    );
  }

  Future<void> _logout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppLocalizations.translate('تسجيل الخروج')),
        content: Text(AppLocalizations.translate('هل تريد تسجيل الخروج من هذا الجهاز؟')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(AppLocalizations.translate('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(AppLocalizations.translate('تسجيل الخروج'))),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    // Revoke this device's push token before dropping the session so the
    // account stops receiving notifications on a device it no longer owns.
    await PushNotificationService.instance.revokeCurrentDevice();
    await AuthService().logout();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  void _about(BuildContext context) => showAboutDialog(
        context: context,
        applicationName: AppConstants.appName,
        applicationVersion: '1.0.0',
        applicationLegalese: AppLocalizations.translate('منصة للمنتجات والخدمات التقنية والأمن والسلامة.'),
        children: [
          Text(
            AppLocalizations.translate(
              'يمكنك الاطلاع على سياسة الخصوصية وشروط الاستخدام من شاشة الإعدادات.',
            ),
            style: TextStyle(fontFamily: 'Cairo', fontSize: 12.5, height: 1.6, color: context.appTextSecondary),
          ),
        ],
      );
}

/// Two-step ownership flow: request a code, then confirm it.
///
/// The new value never reaches the profile endpoint directly; the server keeps
/// it pending until the code is verified.
class _ContactChangeSheet extends StatefulWidget {
  const _ContactChangeSheet({
    required this.controller,
    required this.channel,
    required this.title,
    required this.currentValue,
  });

  final ProfileController controller;
  final String channel;
  final String title;
  final String currentValue;

  @override
  State<_ContactChangeSheet> createState() => _ContactChangeSheetState();
}

class _ContactChangeSheetState extends State<_ContactChangeSheet> {
  final _valueController = TextEditingController();
  final _passwordController = TextEditingController();
  final _codeController = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;
  String? _error;
  String? _info;

  bool get _isEmail => widget.channel == 'email';

  @override
  void dispose() {
    _valueController.dispose();
    _passwordController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.controller.sendContactCode(
      channel: widget.channel,
      value: _valueController.text,
      password: _passwordController.text,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result == null) {
        _error = widget.controller.errorMessage ?? 'تعذر إرسال رمز التحقق.';
      } else {
        _codeSent = true;
        _info = result.valueMasked == null
            ? (result.message ?? 'تم إرسال رمز التحقق.')
            : 'تم إرسال الرمز إلى ${result.valueMasked}';
      }
    });
  }

  Future<void> _confirm() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final ok = await widget.controller.confirmContactCode(
      channel: widget.channel,
      code: _codeController.text,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, _isEmail ? 'تم تحديث البريد الإلكتروني بعد التحقق.' : 'تم تحديث رقم الهاتف بعد التحقق.');
      return;
    }
    setState(() {
      _busy = false;
      _error = widget.controller.errorMessage ?? 'رمز التحقق غير صحيح.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final inputDecoration = _isEmail
        ? InputDecoration(
            labelText: AppLocalizations.translate('البريد الإلكتروني الجديد'),
            prefixIcon: const Icon(Icons.alternate_email),
          )
        : InputDecoration(
            labelText: AppLocalizations.translate('رقم الهاتف الجديد'),
            prefixIcon: const Icon(Icons.phone_outlined),
          );

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 8, 20, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.title,
            style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w800, fontSize: 17, color: context.appTextPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            _isEmail
                ? AppLocalizations.translate('سنرسل رمز تحقق إلى البريد الجديد، ولن يتغير البريد قبل تأكيد الرمز.')
                : AppLocalizations.translate('سنرسل رمز تحقق إلى الرقم الجديد، ولن يتغير الرقم قبل تأكيد الرمز.'),
            style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5, height: 1.6, color: context.appTextSecondary),
          ),
          const SizedBox(height: 14),
          if (!_codeSent) ...[
            TextField(
              controller: _valueController,
              enabled: !_busy,
              keyboardType: _isEmail ? TextInputType.emailAddress : TextInputType.phone,
              autocorrect: false,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              decoration: inputDecoration,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _passwordController,
              enabled: !_busy,
              obscureText: true,
              decoration: InputDecoration(
                labelText: AppLocalizations.translate('كلمة المرور الحالية'),
                prefixIcon: const Icon(Icons.lock_outline),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _sendCode,
              child: _busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(AppLocalizations.translate('إرسال رمز التحقق')),
            ),
          ] else ...[
            if (_info != null)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.appBrandTint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _info!,
                  style: TextStyle(fontFamily: 'Cairo', fontSize: 12, color: context.appTextPrimary),
                ),
              ),
            TextField(
              controller: _codeController,
              enabled: !_busy,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: 'Cairo', fontSize: 22, letterSpacing: 8, fontWeight: FontWeight.w700),
              decoration: InputDecoration(
                labelText: AppLocalizations.translate('رمز التحقق (6 أرقام)'),
                counterText: '',
              ),
              maxLength: 6,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _confirm,
              child: _busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(AppLocalizations.translate('تأكيد الرمز')),
            ),
            TextButton(
              onPressed: _busy ? null : _sendCode,
              child: Text(AppLocalizations.translate('إعادة إرسال الرمز')),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                        _codeSent = false;
                        _codeController.clear();
                        _info = null;
                        _error = null;
                      }),
              child: Text(AppLocalizations.translate('تغيير القيمة المدخلة')),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: TextStyle(fontFamily: 'Cairo', fontSize: 12, color: context.appDanger),
            ),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.profile,
    required this.onImage,
    required this.onChangeEmail,
    required this.onChangePhone,
  });

  final CustomerProfileModel profile;
  final VoidCallback? onImage;
  final VoidCallback onChangeEmail;
  final VoidCallback onChangePhone;

  @override
  Widget build(BuildContext context) {
    final user = profile.user;
    final image = user.profileImage;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Stack(
                  children: [
                    CircleAvatar(
                      radius: 36,
                      backgroundColor: context.appSurfaceMuted,
                      backgroundImage: image == null || image.isEmpty ? null : NetworkImage(image),
                      child: image == null || image.isEmpty
                          ? Icon(Icons.person, size: 38, color: context.appTextSecondary)
                          : null,
                    ),
                    PositionedDirectional(
                      bottom: 0,
                      end: 0,
                      child: InkWell(
                        onTap: onImage,
                        borderRadius: BorderRadius.circular(20),
                        child: CircleAvatar(
                          radius: 13,
                          backgroundColor: context.appPrimary,
                          child: const Icon(Icons.camera_alt_outlined, color: Colors.white, size: 14),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: context.appTextPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _ContactRow(
                        icon: Icons.alternate_email,
                        value: user.email,
                        verified: user.isEmailVerified,
                        onEdit: onChangeEmail,
                        tooltip: AppLocalizations.translate('تغيير البريد الإلكتروني'),
                      ),
                      const SizedBox(height: 4),
                      _ContactRow(
                        icon: Icons.phone_outlined,
                        value: (user.phone ?? '').isEmpty
                            ? AppLocalizations.translate('لم يضف رقم الهاتف')
                            : user.phone!,
                        verified: user.isPhoneVerified,
                        onEdit: onChangePhone,
                        tooltip: AppLocalizations.translate('تغيير رقم الهاتف'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (user.emailVerifiedAt == null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.warning.withOpacity(context.isDarkMode ? 0.18 : 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, size: 16, color: context.isDarkMode ? AppTheme.warning : const Color(0xFF8A5A00)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppLocalizations.translate('بريدك الإلكتروني غير مؤكد بعد. أكده لتأمين استرجاع الحساب.'),
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11.5,
                          height: 1.5,
                          color: context.appTextPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.icon,
    required this.value,
    required this.verified,
    required this.onEdit,
    required this.tooltip,
  });

  final IconData icon;
  final String value;
  final bool verified;
  final VoidCallback onEdit;
  final String tooltip;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon, size: 14, color: context.appTextSecondary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Cairo', fontSize: 12, color: context.appTextSecondary),
            ),
          ),
          if (verified) ...[
            const SizedBox(width: 4),
            Icon(Icons.verified_rounded, size: 14, color: context.appSuccess),
          ],
          const SizedBox(width: 2),
          Tooltip(
            message: tooltip,
            child: InkWell(
              onTap: onEdit,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(Icons.edit_outlined, size: 14, color: context.appPrimary),
              ),
            ),
          ),
        ],
      );
}

class _Stats extends StatelessWidget {
  const _Stats({required this.stats});
  final AccountStats stats;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _Stat(
            icon: Icons.shopping_bag_outlined,
            value: stats.productOrders,
            label: AppLocalizations.translate('طلبات المنتجات'),
            color: context.appPrimary,
          ),
          _Stat(
            icon: Icons.handyman_outlined,
            value: stats.serviceRequests,
            label: AppLocalizations.translate('طلبات الخدمات'),
            color: context.appTextPrimary,
          ),
          _Stat(
            icon: Icons.report_problem_outlined,
            value: stats.complaints,
            label: AppLocalizations.translate('الشكاوى'),
            color: context.appDanger,
          ),
          _Stat(
            icon: Icons.favorite_outline,
            value: stats.favorites,
            label: AppLocalizations.translate('المفضلة'),
            color: context.appSuccess,
          ),
        ],
      );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label, required this.color});

  final IconData icon;
  final int value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 84,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: context.appSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.appBorder),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 6),
            Text(
              '$value',
              style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w800, fontSize: 17, color: context.appTextPrimary),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Cairo', fontSize: 9.5, height: 1.3, color: context.appTextSecondary),
            ),
          ],
        ),
      );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: TextStyle(fontFamily: 'Cairo', fontSize: 15, fontWeight: FontWeight.w800, color: context.appTextPrimary),
      );
}

class _MenuGroup extends StatelessWidget {
  const _MenuGroup({required this.children});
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

class _Option extends StatelessWidget {
  const _Option({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final int? badge;

  @override
  Widget build(BuildContext context) => ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: CircleAvatar(
          backgroundColor: context.appBrandTint,
          child: Icon(icon, color: context.appPrimary, size: 19),
        ),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700, fontSize: 13.5, color: context.appTextPrimary),
        ),
        subtitle: Text(
          subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontFamily: 'Cairo', fontSize: 11, color: context.appTextSecondary),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (badge != null && badge! > 0) Badge(label: Text('$badge')),
            const SizedBox(width: 6),
            Icon(
              Directionality.of(context) == TextDirection.rtl
                  ? Icons.chevron_left_rounded
                  : Icons.chevron_right_rounded,
              color: context.appTextSecondary,
              size: 20,
            ),
          ],
        ),
      );
}
