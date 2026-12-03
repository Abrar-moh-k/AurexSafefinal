import 'package:flutter/material.dart';

import '../../../core/theme/app_responsive.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/aurex_labeled_field.dart';
import '../../../services/delivery_service.dart';

class DeliveryForgotPasswordScreen extends StatefulWidget {
  const DeliveryForgotPasswordScreen({super.key, required this.service});

  final DeliveryService service;

  @override
  State<DeliveryForgotPasswordScreen> createState() =>
      _DeliveryForgotPasswordScreenState();
}

class _DeliveryForgotPasswordScreenState
    extends State<DeliveryForgotPasswordScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  int _step = 0;
  bool _busy = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    if (_email.text.trim().isEmpty || !_email.text.contains('@')) {
      setState(() => _error = 'أدخل بريدًا إلكترونيًا صالحًا.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final msg = await widget.service.requestPasswordReset(_email.text.trim());
      if (mounted) {
        setState(() {
          _info = msg;
          _step = 1;
        });
      }
    } catch (e) {
      if (mounted)
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyCode() async {
    if (_code.text.trim().length < 4) {
      setState(() => _error = 'أدخل رمز التحقق المرسل إلى بريدك.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.service
          .verifyPasswordResetCode(_email.text.trim(), _code.text.trim());
      if (mounted) setState(() => _step = 2);
    } catch (e) {
      if (mounted)
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    if (_password.text.length < 8) {
      setState(
          () => _error = 'كلمة المرور الجديدة يجب أن تكون 8 أحرف على الأقل.');
      return;
    }
    if (_password.text != _confirm.text) {
      setState(() => _error = 'كلمتا المرور غير متطابقتين.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.service.resetPassword(
        email: _email.text.trim(),
        code: _code.text.trim(),
        password: _password.text,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content:
                  Text('تم تحديث كلمة المرور بنجاح. يمكنك تسجيل الدخول الآن.')),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted)
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('استعادة كلمة المرور')),
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: ResponsiveContent(
            maxWidth: 480,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _step == 0
                          ? 'إرسال رمز التحقق'
                          : _step == 1
                              ? 'التحقق من الرمز'
                              : 'تعيين كلمة مرور جديدة',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      _step == 0
                          ? 'أدخل البريد الإلكتروني المرتبط بحساب المندوب لإرسال رمز الاستعادة.'
                          : _step == 1
                              ? 'أدخل رمز التحقق المرسل إلى ${_email.text.trim()}.'
                              : 'اختر كلمة مرور قوية؛ سيتم إنهاء الجلسات الأخرى تلقائيًا.',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: tokens.mutedText),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (_info != null) ...[
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: tokens.successSurface,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.fieldRadius),
                        ),
                        child: Text(_info!,
                            style: TextStyle(color: tokens.success)),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    if (_error != null) ...[
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: tokens.dangerSurface,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.fieldRadius),
                        ),
                        child: Text(_error!,
                            style: TextStyle(color: tokens.danger)),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    if (_step == 0) ...[
                      AurexLabeledField(
                        label: 'البريد الإلكتروني',
                        controller: _email,
                        hint: 'driver@aurexsafe.com',
                        keyboardType: TextInputType.emailAddress,
                        prefixIcon: Icons.email_outlined,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      ElevatedButton(
                        onPressed: _busy ? null : _sendCode,
                        child: _busy
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2.4))
                            : const Text('إرسال رمز التحقق'),
                      ),
                    ] else if (_step == 1) ...[
                      AurexLabeledField(
                        label: 'رمز التحقق',
                        controller: _code,
                        hint: 'أدخل الرمز المرسل',
                        keyboardType: TextInputType.number,
                        prefixIcon: Icons.pin_outlined,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      ElevatedButton(
                        onPressed: _busy ? null : _verifyCode,
                        child: _busy
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2.4))
                            : const Text('تأكيد الرمز'),
                      ),
                    ] else ...[
                      AurexLabeledField(
                        label: 'كلمة المرور الجديدة',
                        controller: _password,
                        hint: '8 أحرف على الأقل',
                        obscureText: true,
                        prefixIcon: Icons.lock_outline_rounded,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AurexLabeledField(
                        label: 'تأكيد كلمة المرور',
                        controller: _confirm,
                        hint: 'أعد كتابة كلمة المرور',
                        obscureText: true,
                        prefixIcon: Icons.lock_reset_outlined,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      ElevatedButton(
                        onPressed: _busy ? null : _reset,
                        child: _busy
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2.4))
                            : const Text('حفظ كلمة المرور'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
