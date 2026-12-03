import 'package:flutter/material.dart';

import '../../../../core/notifications/push_notification_service.dart';
import '../../../../core/routes/app_routes.dart';
import '../controllers/customer_login_controller.dart';
import '../models/login_state.dart';
import '../widgets/customer_login_form.dart';
import '../../../../core/constants/app_constants.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/auth_brand_header.dart';

class CustomerLoginScreen extends StatefulWidget {
  const CustomerLoginScreen({
    super.key,
    this.controller,
  });

  final CustomerLoginController? controller;

  @override
  State<CustomerLoginScreen> createState() => _CustomerLoginScreenState();
}

class _CustomerLoginScreenState extends State<CustomerLoginScreen> {
  late final CustomerLoginController _controller;
  late final bool _ownsController;
  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;

  bool _rememberMe = false;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? CustomerLoginController();
    _ownsController = widget.controller == null;
    _emailController = TextEditingController();
    _passwordController = TextEditingController();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final success = await _controller.login(
      email: _emailController.text,
      password: _passwordController.text,
      rememberMe: _rememberMe,
    );

    if (!mounted || !success) return;

    // Bind this device's push token to the account that just signed in.
    await PushNotificationService.instance.registerForCurrentUser();

    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed(AppRoutes.home);
  }

  void _showLegalSheet({required String title, required List<String> clauses}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.verified_user_outlined, color: Color(0xFFFF6600)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF181A20),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...clauses.map(
                  (clause) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Icon(Icons.circle, size: 7, color: Color(0xFFFF6600)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            clause,
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.5,
                              color: Color(0xFF4B5563),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    child: Text(AppLocalizations.translate('موافق')),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final state = _controller.state;
        final hasGeneralError = state.status == LoginStatus.error && state.message != null && state.fieldErrors.isEmpty;

        return Scaffold(
          backgroundColor: const Color(0xFFF8F9FA),
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            leading: Navigator.of(context).canPop()
                ? IconButton(
                    tooltip: AppLocalizations.translateEnglish("Back"),
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19, color: Color(0xFF111111)),
                  )
                : null,
          ),
          body: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AuthBrandHeader(
                    title: AppLocalizations.translateEnglish('Welcome Back!'),
                    subtitle: AppLocalizations.translateEnglish('Please login to your account'),
                  ),
                  const SizedBox(height: 24),
                  if (hasGeneralError) ...[
                    _ErrorBanner(message: state.message!),
                    const SizedBox(height: 14),
                  ],
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.03),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: CustomerLoginForm(
                      emailController: _emailController,
                      passwordController: _passwordController,
                      rememberMe: _rememberMe,
                      isLoading: state.isLoading,
                      emailError: state.fieldErrors['email'],
                      passwordError: state.fieldErrors['password'],
                      onRememberMeChanged: (value) {
                        setState(() => _rememberMe = value);
                      },
                      onLogin: _submit,
                      onForgotPassword: () => Navigator.of(context).pushNamed(AppRoutes.forgotPassword),
                      onCreateAccount: () => Navigator.of(context).pushNamed(AppRoutes.register),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    AppLocalizations.translateEnglish('By continuing, you agree to our'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11,
                      color: Color(0xFF777777),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _FooterLink(
                        label: AppLocalizations.translateEnglish('Privacy Policy'),
                        onPressed: () => _showLegalSheet(
                          title: AppLocalizations.translate('سياسة الخصوصية'),
                          clauses: const [
                            'تلتزم منصة AurexSafe بحماية بيانات حسابك وعناوين التوصيل وسجل الطلبات وفق معايير التشفير المعتمدة.',
                            'لا يتم مشاركة رقم الهاتف أو العنوان إلا مع التاجر ومندوب التوصيل المكلفين بتنفيذ طلبك فقط.',
                            'يمكنك تعديل بيانات ملفك الشخصي أو إدارة جلساتك في أي وقت من إعدادات الحساب.',
                          ],
                        ),
                      ),
                      const Text(
                        '  •  ',
                        style: TextStyle(color: Color(0xFF777777)),
                      ),
                      _FooterLink(
                        label: AppLocalizations.translateEnglish('Terms of Service'),
                        onPressed: () => _showLegalSheet(
                          title: AppLocalizations.translate('شروط الاستخدام'),
                          clauses: const [
                            'تخضع جميع منتجات وخدمات السلامة والأمن المعروضة في AurexSafe لمراجعة واعتماد الإدارة.',
                            'يتم تأكيد تسليم الطلبات الميدانية عبر رمز التحقق (OTP) لضمان وصول الطلب إلى المستفيد الفعلي.',
                            'يحق للعميل رفع شكوى أو طلب مراجعة على أي طلب من داخل التطبيق لمتابعته من فريق الإدارة.',
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.red.withOpacity(0.25),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 20,
            color: Colors.red,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                color: Colors.red,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FooterLink extends StatelessWidget {
  const _FooterLink({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        padding: EdgeInsets.zero,
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'Poppins',
          fontSize: 11,
          color: Color(0xFFE85D04),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
