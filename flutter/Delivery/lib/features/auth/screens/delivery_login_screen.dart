import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_responsive.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/aurex_labeled_field.dart';
import '../../../models/delivery_ops_models.dart';
import '../../../services/delivery_service.dart';
import 'delivery_forgot_password_screen.dart';
import 'delivery_pending_screen.dart';
import 'delivery_register_screen.dart';

class DeliveryLoginScreen extends StatefulWidget {
  const DeliveryLoginScreen({
    super.key,
    required this.service,
    required this.onSignedIn,
  });

  final DeliveryService service;
  final VoidCallback onSignedIn;

  @override
  State<DeliveryLoginScreen> createState() => _DeliveryLoginScreenState();
}

class _DeliveryLoginScreenState extends State<DeliveryLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  bool _submitting = false;
  bool _obscurePassword = true;
  String? _error;

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.service.login(_identifier.text.trim(), _password.text);
      if (mounted) widget.onSignedIn();
    } on DeliveryAccountBlockedException catch (blocked) {
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DeliveryAccountGateScreen(
            status: blocked.approvalStatus.status,
            approvalStatus: blocked.approvalStatus,
            reason: blocked.approvalStatus.reason ?? blocked.message,
            onRefresh: () => Navigator.of(context).pop(),
            onLogout: () => Navigator.of(context).pop(),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: ResponsiveContent(
            maxWidth: 480,
            padding: EdgeInsets.symmetric(
              horizontal: AppResponsive.horizontalPadding(context),
              vertical: AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 160,
                        maxHeight: 84,
                      ),
                      child: Image.asset(
                        'assets/images/driver_logo.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [tokens.heroStart, tokens.heroEnd],
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
Row(
                        children: [
Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              color: AppColors.softLilac,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Icon(
                              Icons.local_shipping_rounded,
                              color: AppColors.matteCharcoal,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
const Text(
                                  'AurexSafe Delivery',
                                  style: TextStyle(
                                    color: AppColors.pureWhite,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'بوابة مندوبي التوصيل المعتمدين',
                                  style: TextStyle(
                                    color:
                                        AppColors.pureWhite.withOpacity(0.78),
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
_HeroBadge(
                            icon: Icons.verified_user_outlined,
                            label: 'تأكيد OTP رباعي آمن',
                            bg: AppColors.mintGreen.withOpacity(0.18),
                            fg: AppColors.mintGreen,
                          ),
                          _HeroBadge(
                            icon: Icons.my_location_outlined,
                            label: 'تتبع ميداني فوري',
                            bg: AppColors.softLilac.withOpacity(0.18),
                            fg: AppColors.softLilac,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
Text(
                            'تسجيل دخول المندوب',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            'أدخل بريدك الإلكتروني أو رقم هاتفك المسجل وكلمة المرور للوصول إلى مهامك.',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: tokens.mutedText),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          if (_error != null) ...[
                            Container(
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              decoration: BoxDecoration(
                                color: tokens.dangerSurface,
                                borderRadius: BorderRadius.circular(
                                    AppSpacing.fieldRadius),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
Icon(Icons.error_outline_rounded,
                                      color: tokens.danger, size: 20),
                                  const SizedBox(width: AppSpacing.xs),
                                  Expanded(
                                    child: Text(
                                      _error!,
                                      style: TextStyle(
                                        color: tokens.danger,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                          ],
                          AurexLabeledField(
                            label: 'البريد الإلكتروني أو رقم الهاتف',
                            controller: _identifier,
                            hint: 'driver@aurexsafe.com أو 777XXXXXX',
                            keyboardType: TextInputType.emailAddress,
                            prefixIcon: Icons.person_outline_rounded,
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) {
                                return 'أدخل البريد الإلكتروني أو رقم الهاتف';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.md),
                          AurexLabeledField(
                            label: 'كلمة المرور',
                            controller: _password,
                            hint: '••••••••',
                            obscureText: _obscurePassword,
                            prefixIcon: Icons.lock_outline_rounded,
                            suffixIcon: IconButton(
                              tooltip: _obscurePassword
                                  ? 'إظهار كلمة المرور'
                                  : 'إخفاء كلمة المرور',
                              onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword),
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                            validator: (v) {
                              if (v == null || v.isEmpty)
                                return 'أدخل كلمة المرور';
                              if (v.length < 6)
                                return 'كلمة المرور يجب أن تكون 6 أحرف على الأقل';
                              return null;
                            },
                          ),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: TextButton(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => DeliveryForgotPasswordScreen(
                                      service: widget.service),
                                ),
                              ),
                              child: const Text('نسيت كلمة المرور؟'),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          ElevatedButton(
                            onPressed: _submitting ? null : _submit,
                            child: _submitting
                                ? SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: isDark
                                          ? AppColors.matteCharcoal
                                          : AppColors.pureWhite,
                                    ),
                                  )
                                : const Text('تسجيل الدخول'),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final registered = await Navigator.of(context)
                                  .push<DeliveryAccountApprovalStatus>(
                                MaterialPageRoute(
                                  builder: (_) => DeliveryRegisterScreen(
                                      service: widget.service),
                                ),
                              );
                              if (registered != null && context.mounted) {
                                await Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => DeliveryAccountGateScreen(
                                      status: registered.status,
                                      approvalStatus: registered,
                                      onRefresh: () =>
                                          Navigator.of(context).pop(),
                                      onLogout: () =>
                                          Navigator.of(context).pop(),
                                    ),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.person_add_alt_1_outlined,
                                size: 18),
                            label: const Text('تسجيل كمندوب توصيل جديد'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroBadge extends StatelessWidget {
  const _HeroBadge({
    required this.icon,
    required this.label,
    required this.bg,
    required this.fg,
  });

  final IconData icon;
  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSpacing.pillRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
Icon(icon, size: 14, color: fg),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              softWrap: true,
              style: TextStyle(
                  color: fg, fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
