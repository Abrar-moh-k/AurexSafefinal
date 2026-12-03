import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/localization/app_localizations.dart';

class CustomerRegisterForm extends StatefulWidget {
  const CustomerRegisterForm({
    super.key,
    required this.nameController,
    required this.emailController,
    required this.phoneController,
    required this.passwordController,
    required this.confirmPasswordController,
    required this.termsAccepted,
    required this.isLoading,
    required this.errors,
    required this.onTermsChanged,
    required this.onRegister,
    required this.onLogin,
  });

  final TextEditingController nameController;
  final TextEditingController emailController;
  final TextEditingController phoneController;
  final TextEditingController passwordController;
  final TextEditingController confirmPasswordController;
  final bool termsAccepted;
  final bool isLoading;
  final Map<String, String> errors;
  final ValueChanged<bool> onTermsChanged;
  final VoidCallback onRegister;
  final VoidCallback onLogin;

  @override
  State<CustomerRegisterForm> createState() => _CustomerRegisterFormState();
}

class _CustomerRegisterFormState extends State<CustomerRegisterForm> {
  bool _obscurePassword = true;
  bool _obscureConfirmation = true;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _field(
          label: AppLocalizations.translateEnglish('Full Name'),
          hint: AppLocalizations.translateEnglish('Enter your full name'),
          controller: widget.nameController,
          icon: Icons.person_outline,
          errorKey: 'name',
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.name],
        ),
        const SizedBox(height: 16),
        _field(
          label: AppLocalizations.translateEnglish('Email'),
          hint: AppLocalizations.translateEnglish('Enter your email'),
          controller: widget.emailController,
          icon: Icons.mail_outline,
          errorKey: 'email',
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.email],
        ),
        const SizedBox(height: 16),
        _field(
          label: AppLocalizations.translateEnglish('Phone Number'),
          hint: AppLocalizations.translateEnglish('Enter your phone number'),
          controller: widget.phoneController,
          icon: Icons.link,
          errorKey: 'phone',
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.telephoneNumber],
        ),
        const SizedBox(height: 16),
        _field(
          label: AppLocalizations.translateEnglish('Password'),
          hint: AppLocalizations.translateEnglish('Enter your password'),
          controller: widget.passwordController,
          icon: Icons.lock_outline,
          errorKey: 'password',
          obscureText: _obscurePassword,
          textInputAction: TextInputAction.next,
          suffixIcon: IconButton(
            onPressed: widget.isLoading
                ? null
                : () => setState(() => _obscurePassword = !_obscurePassword),
            icon: Icon(
              _obscurePassword
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
            ),
          ),
        ),
        const SizedBox(height: 16),
        _field(
          label: AppLocalizations.translateEnglish('Confirm Password'),
          hint: AppLocalizations.translateEnglish('Confirm your password'),
          controller: widget.confirmPasswordController,
          icon: Icons.lock_outline,
          errorKey: 'password_confirmation',
          obscureText: _obscureConfirmation,
          textInputAction: TextInputAction.done,
          suffixIcon: IconButton(
            onPressed: widget.isLoading
                ? null
                : () => setState(
                      () => _obscureConfirmation = !_obscureConfirmation,
                    ),
            icon: Icon(
              _obscureConfirmation
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              value: widget.termsAccepted,
              activeColor: const Color(AppColors.darkBlue),
              onChanged: widget.isLoading
                  ? null
                  : (value) => widget.onTermsChanged(value ?? false),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text.rich(
                  TextSpan(
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11,
                      color: Color(AppColors.textPrimary),
                    ),
                    children: [
                      TextSpan(text: '${AppLocalizations.translateEnglish('I agree to the')} '),
                      TextSpan(
                        text: AppLocalizations.translateEnglish('Terms of Service'),
                        style: const TextStyle(
                          color: Color(AppColors.darkBlue),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextSpan(text: ' ${AppLocalizations.translateEnglish('and')} '),
                      TextSpan(
                        text: AppLocalizations.translateEnglish('Privacy Policy'),
                        style: const TextStyle(
                          color: Color(AppColors.darkBlue),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        if (widget.errors['terms_accepted'] != null)
          Padding(
            padding: const EdgeInsets.only(left: 12, top: 2),
            child: Text(
              widget.errors['terms_accepted']!,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 11,
                color: Color(AppColors.error),
              ),
            ),
          ),
        const SizedBox(height: 16),
        SizedBox(
          height: 50,
          child: ElevatedButton(
            onPressed: widget.isLoading ? null : widget.onRegister,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(AppColors.orange),
              foregroundColor: Colors.white,
            ),
            child: widget.isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    AppLocalizations.translateEnglish('CREATE ACCOUNT'),
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${AppLocalizations.translateEnglish('Already have an account?')} ',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                color: Color(AppColors.textSecondary),
              ),
            ),
            TextButton(
              onPressed: widget.isLoading ? null : widget.onLogin,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                AppLocalizations.translateEnglish('Login'),
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  color: Color(AppColors.darkBlue),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _field({
    required String label,
    required String hint,
    required TextEditingController controller,
    required IconData icon,
    required String errorKey,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    Iterable<String>? autofillHints,
    bool obscureText = false,
    Widget? suffixIcon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(AppColors.textPrimary),
          ),
        ),
        const SizedBox(height: 7),
        TextField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          autofillHints: autofillHints,
          enabled: !widget.isLoading,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon),
            suffixIcon: suffixIcon,
            errorText: widget.errors[errorKey],
          ),
        ),
      ],
    );
  }
}
