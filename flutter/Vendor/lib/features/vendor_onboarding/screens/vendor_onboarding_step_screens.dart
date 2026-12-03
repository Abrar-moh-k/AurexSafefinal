import 'package:flutter/material.dart';

import '../../vendor_auth/controllers/vendor_auth_controller.dart';
import '../vendor_onboarding.dart';

/// Named step screens for the ten-step merchant onboarding workflow.
///
/// Each class below is a *real* entry point with its own route and AppBar, but
/// they deliberately share one implementation: [VendorOnboardingHubScreen]
/// already owns the form state, validation, progress model and API contracts for
/// all ten steps. Duplicating that form logic per step would mean ten copies of
/// the same save/validate code drifting apart, so these wrappers only fix the
/// step and hide the step switcher. The user-visible behaviour is a standalone
/// screen per step, exactly as the specification describes.

class _OnboardingStepScreen extends StatelessWidget {
  const _OnboardingStepScreen({
    required this.title,
    required this.step,
    this.authController,
  });

  final String title;
  final int step;
  final VendorAuthController? authController;

  @override
  Widget build(BuildContext context) => VendorOnboardingHubScreen(
        authController: authController,
        initialStep: step,
        restrictToStep: true,
        title: title,
      );
}

/// STEP 01 — the account itself (legal owner name, email, phone, password,
/// terms + privacy) is created by `VendorRegisterScreen`; this screen is what
/// opens right after it, so the merchant lands on the contact-verification step
/// of the same flow instead of a dead end.
class VendorAccountCreatedScreen extends StatelessWidget {
  const VendorAccountCreatedScreen({super.key, this.authController});

  final VendorAuthController? authController;

  @override
  Widget build(BuildContext context) => _OnboardingStepScreen(
        title: 'التحقق من بيانات التواصل',
        step: 0,
        authController: authController,
      );
}

/// STEP 02 — email + phone OTP (send, resend timer, verify, change number).
class VendorContactVerificationScreen extends StatelessWidget {
  const VendorContactVerificationScreen({super.key, this.authController});

  final VendorAuthController? authController;

  @override
  Widget build(BuildContext context) => _OnboardingStepScreen(
        title: 'التحقق من البريد والهاتف',
        step: 0,
        authController: authController,
      );
}

/// STEP 03 — legal entity type and what the merchant sells (products,
/// services, or both). Drives which later requirements become mandatory.
class VendorBusinessTypeScreen extends StatelessWidget {
  const VendorBusinessTypeScreen({super.key, this.authController});

  final VendorAuthController? authController;

  @override
  Widget build(BuildContext context) => _OnboardingStepScreen(
        title: 'نوع الكيان والنشاط التجاري',
        step: 1,
        authController: authController,
      );
}

/// STEP 04 — legal business name, trade name, registration number and dates,
/// country/city/registered address.
class VendorBusinessInformationScreen extends StatelessWidget {
  const VendorBusinessInformationScreen({super.key, this.authController});

  final VendorAuthController? authController;

  @override
  Widget build(BuildContext context) => _OnboardingStepScreen(
        title: 'البيانات القانونية للمنشأة',
        step: 2,
        authController: authController,
      );
}

/// STEP 05 — authorized representative and proof of authority.
class VendorRepresentativeScreen extends StatelessWidget {
  const VendorRepresentativeScreen({super.key, this.authController});

  final VendorAuthController? authController;

  @override
  Widget build(BuildContext context) => _OnboardingStepScreen(
        title: 'الممثل النظامي المفوض',
        step: 3,
        authController: authController,
      );
}

/// STEP 06 — document vault (commercial registration, licences, tax
/// certificate, owner ID, representative ID, proof of address, authorization).
class VendorDocumentsScreen extends StatelessWidget {
  const VendorDocumentsScreen({super.key, this.authController});

  final VendorAuthController? authController;

  @override
  Widget build(BuildContext context) => _OnboardingStepScreen(
        title: 'خزنة الوثائق الرسمية',
        step: 4,
        authController: authController,
      );
}

/// STEP 07 — store identity: logo, cover, description, support channels,
/// coverage cities.
class VendorStoreSetupScreen extends StatelessWidget {
  const VendorStoreSetupScreen({super.key, this.authController});

  final VendorAuthController? authController;

  @override
  Widget build(BuildContext context) => _OnboardingStepScreen(
        title: 'الهوية التجارية للمتجر',
        step: 5,
        authController: authController,
      );
}

/// STEP 08 — preparation time, warehouses, return/warranty/cancellation
/// policies and service SLAs.
class VendorOperationsSetupScreen extends StatelessWidget {
  const VendorOperationsSetupScreen({super.key, this.authController});

  final VendorAuthController? authController;

  @override
  Widget build(BuildContext context) => _OnboardingStepScreen(
        title: 'السياسات والتشغيل',
        step: 6,
        authController: authController,
      );
}

/// STEP 09 — bank account / IBAN and the merchant settlement agreement.
class VendorFinancialSetupScreen extends StatelessWidget {
  const VendorFinancialSetupScreen({super.key, this.authController});

  final VendorAuthController? authController;

  @override
  Widget build(BuildContext context) => _OnboardingStepScreen(
        title: 'الحساب البنكي والتسويات',
        step: 7,
        authController: authController,
      );
}

/// STEP 10 — review every section, accept the declarations, submit for review.
class VendorOnboardingReviewScreen extends StatelessWidget {
  const VendorOnboardingReviewScreen({super.key, this.authController});

  final VendorAuthController? authController;

  @override
  Widget build(BuildContext context) => _OnboardingStepScreen(
        title: 'المراجعة والإرسال للاعتماد',
        step: 8,
        authController: authController,
      );
}

/// Status dashboard: completion percentage, per-section state, reviewer notes
/// and rejected/suspended explanations.
class VendorOnboardingDashboardScreen extends StatelessWidget {
  const VendorOnboardingDashboardScreen({super.key, this.authController});

  final VendorAuthController? authController;

  @override
  Widget build(BuildContext context) => VendorOnboardingHubScreen(authController: authController);
}
