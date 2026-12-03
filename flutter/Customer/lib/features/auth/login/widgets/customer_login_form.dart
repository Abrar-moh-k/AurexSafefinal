import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';

import '../../../../core/localization/app_localizations.dart';

class CustomerLoginForm extends StatefulWidget {
  const CustomerLoginForm({
    super.key,
    required this.emailController,
    required this.passwordController,
    required this.rememberMe,
    required this.isLoading,
    required this.emailError,
    required this.passwordError,
    required this.onRememberMeChanged,
    required this.onLogin,
    required this.onForgotPassword,
    required this.onCreateAccount,
  });

  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool rememberMe;
  final bool isLoading;
  final String? emailError;
  final String? passwordError;
  final ValueChanged<bool> onRememberMeChanged;
  final VoidCallback onLogin;
  final VoidCallback onForgotPassword;
  final VoidCallback onCreateAccount;

  @override
  State<CustomerLoginForm> createState() => _CustomerLoginFormState();
}

class _CustomerLoginFormState extends State<CustomerLoginForm> {
  bool _obscurePassword = true;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppLocalizations.translateEnglish('Email'),
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Color(AppColors.textPrimary),
          ),
        ),
        SizedBox(height: 8),
        TextField(
          controller: widget.emailController,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: [AutofillHints.username, AutofillHints.email],
          enabled: !widget.isLoading,
          decoration: InputDecoration(
            hintText: AppLocalizations.translateEnglish("Enter your email"),
            prefixIcon: Icon(Icons.mail_outline),
            errorText: widget.emailError,
          ),
        ),
        SizedBox(height: 18),
        Text(
          AppLocalizations.translateEnglish('Password'),
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Color(AppColors.textPrimary),
          ),
        ),
        SizedBox(height: 8),
        TextField(
          controller: widget.passwordController,
          obscureText: _obscurePassword,
          textInputAction: TextInputAction.done,
          autofillHints: [AutofillHints.password],
          enabled: !widget.isLoading,
          onSubmitted: (_) => widget.onLogin(),
          decoration: InputDecoration(
            hintText: AppLocalizations.translateEnglish("Enter your password"),
            prefixIcon: Icon(Icons.lock_outline),
            errorText: widget.passwordError,
            suffixIcon: IconButton(
              tooltip: AppLocalizations.translateEnglish(_obscurePassword ? 'Show password' : 'Hide password'),
              onPressed: widget.isLoading
                  ? null
                  : () => setState(() {
                        _obscurePassword = !_obscurePassword;
                      }),
              icon: Icon(
                _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
              ),
            ),
          ),
        ),
        SizedBox(height: 8),
        Row(
          children: [
            Checkbox(
              value: widget.rememberMe,
              activeColor: Color(AppColors.darkBlue),
              onChanged: widget.isLoading ? null : (value) => widget.onRememberMeChanged(value ?? false),
            ),
            Text(
              AppLocalizations.translateEnglish('Remember Me'),
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                color: Color(AppColors.textPrimary),
              ),
            ),
            Spacer(),
            TextButton(
              onPressed: widget.isLoading ? null : widget.onForgotPassword,
              child: Text(
                AppLocalizations.translateEnglish('Forgot Password?'),
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  color: Color(AppColors.darkBlue),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 12),
        SizedBox(
          height: 50,
          child: ElevatedButton(
            onPressed: widget.isLoading ? null : widget.onLogin,
            child: widget.isLoading
                ? SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    AppLocalizations.translateEnglish('LOGIN'),
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
          ),
        ),
        SizedBox(height: 22),
        Row(
          children: [
            Expanded(child: Divider(color: Color(AppColors.border))),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: Text(
                AppLocalizations.translateEnglish('OR'),
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  color: Color(AppColors.textSecondary),
                ),
              ),
            ),
            Expanded(child: Divider(color: Color(AppColors.border))),
          ],
        ),
        SizedBox(height: 22),
        SizedBox(
          height: 50,
          child: OutlinedButton(
            onPressed: widget.isLoading ? null : widget.onCreateAccount,
            style: OutlinedButton.styleFrom(
              foregroundColor: Color(AppColors.darkBlue),
              side: BorderSide(color: Color(AppColors.darkBlue)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              AppLocalizations.translateEnglish('CREATE NEW ACCOUNT'),
              style: TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
