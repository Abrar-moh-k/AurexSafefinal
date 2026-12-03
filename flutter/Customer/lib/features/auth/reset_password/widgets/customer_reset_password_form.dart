import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';

import '../../../../core/localization/app_localizations.dart';

class CustomerResetPasswordForm extends StatefulWidget {
  const CustomerResetPasswordForm({
    super.key,
    required this.newPasswordController,
    required this.confirmPasswordController,
    required this.isLoading,
    required this.errorMessage,
    required this.onSubmit,
  });

  final TextEditingController newPasswordController;
  final TextEditingController confirmPasswordController;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onSubmit;

  @override
  State<CustomerResetPasswordForm> createState() => _CustomerResetPasswordFormState();
}

class _CustomerResetPasswordFormState extends State<CustomerResetPasswordForm> {
  bool _obscureNewPassword = true;
  bool _obscureConfirmation = true;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppLocalizations.translateEnglish('New Password'),
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Color(AppColors.textPrimary),
          ),
        ),
        SizedBox(height: 8),
        TextField(
          controller: widget.newPasswordController,
          obscureText: _obscureNewPassword,
          textInputAction: TextInputAction.next,
          enabled: !widget.isLoading,
          decoration: InputDecoration(
            hintText: AppLocalizations.translateEnglish("Enter your new password"),
            prefixIcon: Icon(Icons.lock_outline),
            suffixIcon: IconButton(
              onPressed: widget.isLoading
                  ? null
                  : () => setState(
                        () => _obscureNewPassword = !_obscureNewPassword,
                      ),
              icon: Icon(
                _obscureNewPassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
              ),
            ),
          ),
        ),
        SizedBox(height: 18),
        Text(
          AppLocalizations.translateEnglish('Confirm Password'),
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Color(AppColors.textPrimary),
          ),
        ),
        SizedBox(height: 8),
        TextField(
          controller: widget.confirmPasswordController,
          obscureText: _obscureConfirmation,
          textInputAction: TextInputAction.done,
          enabled: !widget.isLoading,
          onSubmitted: (_) => widget.onSubmit(),
          decoration: InputDecoration(
            hintText: AppLocalizations.translateEnglish("Confirm your new password"),
            prefixIcon: Icon(Icons.lock_outline),
            errorText: widget.errorMessage,
            suffixIcon: IconButton(
              onPressed: widget.isLoading
                  ? null
                  : () => setState(
                        () => _obscureConfirmation = !_obscureConfirmation,
                      ),
              icon: Icon(
                _obscureConfirmation ? Icons.visibility_outlined : Icons.visibility_off_outlined,
              ),
            ),
          ),
        ),
        SizedBox(height: 10),
        Text(
          AppLocalizations.translateEnglish('Use at least 8 characters for your new password.'),
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 11,
            color: Color(AppColors.textSecondary),
          ),
        ),
        SizedBox(height: 22),
        SizedBox(
          height: 50,
          child: ElevatedButton(
            onPressed: widget.isLoading ? null : widget.onSubmit,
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
                    AppLocalizations.translateEnglish('RESET PASSWORD'),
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
