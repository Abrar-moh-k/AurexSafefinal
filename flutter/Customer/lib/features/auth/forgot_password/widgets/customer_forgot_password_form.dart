import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';

import '../../../../core/localization/app_localizations.dart';

class CustomerForgotPasswordForm extends StatelessWidget {
  const CustomerForgotPasswordForm({
    super.key,
    required this.emailController,
    required this.isLoading,
    required this.errorMessage,
    required this.onSubmit,
  });

  final TextEditingController emailController;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppLocalizations.translateEnglish('Email Address'),
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Color(AppColors.textPrimary),
          ),
        ),
        SizedBox(height: 8),
        TextField(
          controller: emailController,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autofillHints: [AutofillHints.email],
          enabled: !isLoading,
          onSubmitted: (_) => onSubmit(),
          decoration: InputDecoration(
            hintText: AppLocalizations.translateEnglish("Enter your email address"),
            prefixIcon: Icon(Icons.mail_outline),
            errorText: errorMessage,
          ),
        ),
        SizedBox(height: 22),
        SizedBox(
          height: 50,
          child: ElevatedButton.icon(
            onPressed: isLoading ? null : onSubmit,
            icon: isLoading
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : Icon(Icons.send_outlined, size: 20),
            label: Text(
              isLoading
                  ? AppLocalizations.translateEnglish('Sending...')
                  : AppLocalizations.translateEnglish('Send Reset Link'),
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
