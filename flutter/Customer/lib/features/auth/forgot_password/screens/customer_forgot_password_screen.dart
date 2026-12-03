import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/routes/app_routes.dart';
import '../controllers/customer_forgot_password_controller.dart';
import '../models/forgot_password_state.dart';
import '../widgets/customer_forgot_password_form.dart';

import '../../../../core/localization/app_localizations.dart';

class CustomerForgotPasswordScreen extends StatefulWidget {
  const CustomerForgotPasswordScreen({
    super.key,
    this.controller,
  });

  final CustomerForgotPasswordController? controller;

  @override
  State<CustomerForgotPasswordScreen> createState() => _CustomerForgotPasswordScreenState();
}

class _CustomerForgotPasswordScreenState extends State<CustomerForgotPasswordScreen> {
  late final CustomerForgotPasswordController _controller;
  late final bool _ownsController;
  late final TextEditingController _emailController;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? CustomerForgotPasswordController();
    _ownsController = widget.controller == null;
    _emailController = TextEditingController();
  }

  @override
  void dispose() {
    _emailController.dispose();
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    await _controller.requestReset(email: _emailController.text);
  }

  void _backToLogin() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacementNamed(AppRoutes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final state = _controller.state;
        final isSuccess = state.status == ForgotPasswordStatus.success;
        final isError = state.status == ForgotPasswordStatus.error;

        return Scaffold(
          backgroundColor: const Color(0xFFF8F9FA),
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              tooltip: AppLocalizations.translateEnglish("Back to Login"),
              onPressed: state.isLoading ? null : _backToLogin,
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19, color: Color(0xFF111111)),
            ),
          ),
          body: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Image.asset(
                      AppConstants.logoAsset,
                      width: 95,
                      height: 95,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.shield_outlined,
                        size: 80,
                        color: Color(0xFFE85D04),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: Text.rich(
                      TextSpan(
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                        children: [
                          const TextSpan(
                            text: 'Aurex',
                            style: TextStyle(color: Color(0xFF111111)),
                          ),
                          TextSpan(
                            text: 'Safe',
                            style: TextStyle(color: Color(0xFFE85D04)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    AppLocalizations.translateEnglish('Forgot Password?'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF111111),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    AppLocalizations.translateEnglish(
                        'No worries! Enter your email address\nand we’ll send you instructions to\nreset your password.'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      height: 1.5,
                      color: Color(0xFF777777),
                    ),
                  ),
                  const SizedBox(height: 28),
                  if (isSuccess) ...[
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFE5E7EB)),
                      ),
                      child: Column(
                        children: [
                          _InfoBanner(
                            message: state.message ??
                                AppLocalizations.translateEnglish('Reset instructions have been sent.'),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            AppLocalizations.translateEnglish(
                                'Please check your inbox and spam folder.\nThe reset link is valid for a limited time.'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 12,
                              height: 1.5,
                              color: Color(0xFF777777),
                            ),
                          ),
                          const SizedBox(height: 20),
                          OutlinedButton(
                            onPressed: _backToLogin,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFE85D04),
                              side: const BorderSide(color: Color(0xFFE85D04), width: 1.5),
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: Text(
                              AppLocalizations.translateEnglish('BACK TO LOGIN'),
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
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
                      child: Column(
                        children: [
                          CustomerForgotPasswordForm(
                            emailController: _emailController,
                            isLoading: state.isLoading,
                            errorMessage: isError ? state.message : null,
                            onSubmit: _submit,
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              const Expanded(child: Divider(color: Color(0xFFE5E7EB))),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                child: Text(
                                  AppLocalizations.translateEnglish('OR'),
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 12,
                                    color: Color(0xFF777777),
                                  ),
                                ),
                              ),
                              const Expanded(child: Divider(color: Color(0xFFE5E7EB))),
                            ],
                          ),
                          const SizedBox(height: 16),
                          TextButton.icon(
                            onPressed: state.isLoading ? null : _backToLogin,
                            style: TextButton.styleFrom(foregroundColor: const Color(0xFFE85D04)),
                            icon: const Icon(Icons.arrow_back_rounded, size: 18),
                            label: Text(
                              AppLocalizations.translateEnglish('Back to Login'),
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (!isSuccess) ...[
                    const SizedBox(height: 16),
                    const _SecurityNote(),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFE85D04).withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFE85D04).withOpacity(0.25),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 20,
            color: Color(0xFFE85D04),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                height: 1.4,
                color: Color(0xFF111111),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SecurityNote extends StatelessWidget {
  const _SecurityNote();

  @override
  Widget build(BuildContext context) {
    return Text(
      AppLocalizations.translateEnglish('For your security, we will not reveal whether an email is registered.'),
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontFamily: 'Poppins',
        fontSize: 11,
        color: Color(0xFF777777),
      ),
    );
  }
}
