import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/vendor_ui_kit.dart';
import '../../vendor_onboarding/vendor_onboarding.dart';
import '../controllers/vendor_auth_controller.dart';
import '../models/vendor_auth_models.dart';

class VendorSplashScreen extends StatelessWidget {
  const VendorSplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(AppColors.deepIndigo),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 220,
                height: 132,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: const [
                    BoxShadow(color: Color(0x405B2EFF), blurRadius: 36, offset: Offset(0, 12)),
                  ],
                ),
                child: Image.asset(
                  AppConstants.logoAsset,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.shield_outlined,
                    size: 64,
                    color: Color(AppColors.electricViolet),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'AurexSafe Vendor',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'بوابة التجار ومزودي حلول الأمن والسلامة المعتمدين',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 13.5),
              ),
              const SizedBox(height: 28),
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 2.6, color: Color(AppColors.goldAccent)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class VendorLoginScreen extends StatefulWidget {
  const VendorLoginScreen({super.key, required this.controller});

  final VendorAuthController controller;

  @override
  State<VendorLoginScreen> createState() => _VendorLoginScreenState();
}

class _VendorLoginScreenState extends State<VendorLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await widget.controller.login(
      email: _emailCtrl.text.trim(),
      password: _passwordCtrl.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      gradient: const LinearGradient(
                        colors: [
                          Color(AppColors.deepIndigo),
                          Color(AppColors.executiveNavy),
                          Color(AppColors.electricViolet),
                        ],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 170,
                          height: 86,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Image.asset(
                            AppConstants.logoAsset,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.storefront_rounded,
                              size: 44,
                              color: Color(AppColors.electricViolet),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'بوابة التاجر التنفيذية',
                          style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'إدارة الكتالوج، المخزون، الطلبات، عروض الأسعار، والمحفظة المالية',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white70, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(AppColors.hairlineBorder)),
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'تسجيل الدخول إلى متجرك',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'إذا كان حسابك قيد التوثيق، سيتم نقلك تلقائيًا لاستكمال ملف الاعتماد (KYB).',
                            style: TextStyle(fontSize: 12.5, color: Color(AppColors.textSecondary)),
                          ),
                          if (widget.controller.errorMessage != null) ...[
                            const SizedBox(height: 14),
                            VendorAlertBanner(
                              severity: 'error',
                              title: 'تنبيه تسجيل الدخول',
                              message: widget.controller.errorMessage!,
                            ),
                          ],
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'البريد الإلكتروني الرسمي',
                              prefixIcon: Icon(Icons.alternate_email_rounded),
                            ),
                            validator: (v) =>
                                (v == null || !v.contains('@')) ? 'يرجى إدخال بريد إلكتروني صحيح.' : null,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _passwordCtrl,
                            obscureText: _obscure,
                            onFieldSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              labelText: 'كلمة المرور',
                              prefixIcon: const Icon(Icons.lock_outline_rounded),
                              suffixIcon: IconButton(
                                onPressed: () => setState(() => _obscure = !_obscure),
                                icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                              ),
                            ),
                            validator: (v) =>
                                (v == null || v.length < 6) ? 'يرجى إدخال كلمة المرور.' : null,
                          ),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: TextButton(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => VendorForgotPasswordScreen(controller: widget.controller),
                                  ),
                                );
                              },
                              child: const Text('نسيت كلمة المرور؟'),
                            ),
                          ),
                          const SizedBox(height: 4),
                          ElevatedButton.icon(
                            onPressed: widget.controller.isLoading ? null : _submit,
                            icon: widget.controller.isLoading
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : const Icon(Icons.login_rounded, size: 19),
                            label: Text(widget.controller.isLoading ? 'جارٍ التحقق...' : 'دخول لبوابة التاجر'),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => VendorRegisterScreen(controller: widget.controller),
                                ),
                              );
                            },
                            icon: const Icon(Icons.verified_outlined, size: 19),
                            label: const Text('تسجيل منشأة / تاجر جديد (KYB)'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class VendorRegisterScreen extends StatefulWidget {
  const VendorRegisterScreen({super.key, required this.controller});

  final VendorAuthController controller;

  @override
  State<VendorRegisterScreen> createState() => _VendorRegisterScreenState();
}

class _VendorRegisterScreenState extends State<VendorRegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _storeNameCtrl = TextEditingController();
  final _storeDescCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  String _businessType = 'company';
  bool _termsAccepted = false;

  @override
  void dispose() {
    for (final c in [_nameCtrl, _emailCtrl, _phoneCtrl, _storeNameCtrl, _storeDescCtrl, _passwordCtrl, _confirmCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final ok = await widget.controller.register(
      body: {
        'owner_name': _nameCtrl.text.trim(),
        'email': _emailCtrl.text.trim().toLowerCase(),
        'phone': _phoneCtrl.text.trim(),
        'business_type': _businessType,
        'store_name': _storeNameCtrl.text.trim(),
        'store_description': _storeDescCtrl.text.trim(),
        'password': _passwordCtrl.text,
        'password_confirmation': _confirmCtrl.text,
        'terms_accepted': _termsAccepted,
      },
    );
    if (ok && mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('انضمام تاجر / مزود معتمد')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: VendorSectionCard(
                title: 'الخطوة التأسيسية لإنشاء حساب المنشأة',
                subtitle: 'بعد إنشاء الحساب ستنتقل مباشرة لبوابة استكمال الوثائق الرسمية والآيبان البنكي.',
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.controller.errorMessage != null) ...[
                        VendorAlertBanner(
                          severity: 'error',
                          title: 'تعذر إنشاء الحساب',
                          message: widget.controller.errorMessage!,
                        ),
                        const SizedBox(height: 14),
                      ],
                      DropdownButtonFormField<String>(
                        value: _businessType,
                        decoration: const InputDecoration(
                          labelText: 'تصنيف الكيان التجاري / المهني',
                          prefixIcon: Icon(Icons.domain_rounded),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'company', child: Text('شركة تجارية / صناعية')),
                          DropdownMenuItem(value: 'establishment', child: Text('مؤسسة تجارية')),
                          DropdownMenuItem(value: 'engineering_office', child: Text('مكتب استشارات هندسية للسلامة')),
                          DropdownMenuItem(value: 'individual_technician', child: Text('فني سلامة مستقل (وثيقة عمل حر)')),
                        ],
                        onChanged: (v) => setState(() => _businessType = v ?? 'company'),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'اسم المسؤول / الممثل النظامي *',
                          prefixIcon: Icon(Icons.person_outline_rounded),
                        ),
                        validator: (v) => (v == null || v.trim().length < 2) ? 'يرجى إدخال الاسم الكامل.' : null,
                      ),
                      const SizedBox(height: 12),
                      VendorResponsiveGrid(
                        mobileColumns: 1,
                        tabletColumns: 2,
                        desktopColumns: 2,
                        children: [
                          TextFormField(
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'البريد الإلكتروني الرسمي *',
                              prefixIcon: Icon(Icons.email_outlined),
                            ),
                            validator: (v) => (v == null || !v.contains('@')) ? 'بريد غير صالح.' : null,
                          ),
                          TextFormField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'رقم الجوال *',
                              hintText: '+9665XXXXXXXX',
                              prefixIcon: Icon(Icons.phone_iphone_rounded),
                            ),
                            validator: (v) => (v == null || v.trim().length < 7) ? 'رقم جوال غير صالح.' : null,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _storeNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'الاسم التجاري للمتجر / المكتب *',
                          prefixIcon: Icon(Icons.storefront_outlined),
                        ),
                        validator: (v) => (v == null || v.trim().length < 2) ? 'يرجى إدخال اسم المتجر.' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _storeDescCtrl,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'وصف موجز لتخصص المتجر أو الخدمات *',
                        ),
                        validator: (v) =>
                            (v == null || v.trim().length < 10) ? 'يرجى كتابة وصف لا يقل عن 10 أحرف.' : null,
                      ),
                      const SizedBox(height: 12),
                      VendorResponsiveGrid(
                        mobileColumns: 1,
                        tabletColumns: 2,
                        desktopColumns: 2,
                        children: [
                          TextFormField(
                            controller: _passwordCtrl,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'كلمة المرور (8 أحرف فأكثر) *',
                              prefixIcon: Icon(Icons.lock_outline_rounded),
                            ),
                            validator: (v) => (v == null || v.length < 8) ? '8 أحرف على الأقل.' : null,
                          ),
                          TextFormField(
                            controller: _confirmCtrl,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'تأكيد كلمة المرور *',
                              prefixIcon: Icon(Icons.lock_reset_rounded),
                            ),
                            validator: (v) => v != _passwordCtrl.text ? 'كلمتا المرور غير متطابقتين.' : null,
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _termsAccepted,
                        onChanged: widget.controller.isLoading
                            ? null
                            : (value) => setState(() => _termsAccepted = value ?? false),
                        title: const Text('أوافق على الشروط وسياسة الخصوصية *'),
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                      const SizedBox(height: 8),
                      ElevatedButton.icon(
                        onPressed: widget.controller.isLoading ? null : _submit,
                        icon: const Icon(Icons.arrow_back_rounded, size: 18),
                        label: Text(
                          widget.controller.isLoading ? 'جارٍ إنشاء الحساب...' : 'إنشاء الحساب والبدء بالتوثيق (KYB)',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class VendorForgotPasswordScreen extends StatefulWidget {
  const VendorForgotPasswordScreen({super.key, required this.controller});

  final VendorAuthController controller;

  @override
  State<VendorForgotPasswordScreen> createState() => _VendorForgotPasswordScreenState();
}

class _VendorForgotPasswordScreenState extends State<VendorForgotPasswordScreen> {
  final _emailCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  int _step = 0;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _codeCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    String? err;
    if (_step == 0) {
      err = await widget.controller.forgotPassword(_emailCtrl.text.trim());
      if (err == null) _step = 1;
    } else if (_step == 1) {
      err = await widget.controller.verifyResetCode(email: _emailCtrl.text.trim(), code: _codeCtrl.text.trim());
      if (err == null) _step = 2;
    } else {
      err = await widget.controller.resetPassword(
        email: _emailCtrl.text.trim(),
        code: _codeCtrl.text.trim(),
        password: _passCtrl.text,
        confirmation: _confirmCtrl.text,
      );
      if (err == null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تعيين كلمة المرور الجديدة بنجاح.')),
        );
        Navigator.of(context).pop();
        return;
      }
    }
    if (mounted) {
      setState(() {
        _error = err;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('استعادة كلمة المرور')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: VendorSectionCard(
              title: switch (_step) {
                0 => '1. أدخل بريد حساب التاجر',
                1 => '2. أدخل رمز التحقق المرسل',
                _ => '3. تعيين كلمة مرور جديدة',
              },
              subtitle: 'تُطبق سياسة الأمان لإلغاء الجلسات القديمة فور تحديث كلمة المرور.',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error != null) ...[
                    VendorAlertBanner(severity: 'error', title: 'تنبيه', message: _error!),
                    const SizedBox(height: 12),
                  ],
                  if (_step == 0)
                    TextField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'البريد الإلكتروني'),
                    ),
                  if (_step == 1)
                    TextField(
                      controller: _codeCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'رمز الاستعادة (6 أرقام)'),
                    ),
                  if (_step == 2) ...[
                    TextField(
                      controller: _passCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'كلمة المرور الجديدة'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _confirmCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'تأكيد كلمة المرور الجديدة'),
                    ),
                  ],
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _busy ? null : _next,
                    child: Text(_busy ? 'جارٍ التنفيذ...' : 'متابعة'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class VendorAccountStatusScreen extends StatelessWidget {
  const VendorAccountStatusScreen({
    super.key,
    required this.vendor,
    required this.controller,
  });

  final VendorAccount vendor;
  final VendorAuthController controller;

  @override
  Widget build(BuildContext context) {
    //Suspended or rejected without onboarding session shows clear executive status + re-login option;
    //Pending / resubmission / additional info launches the full 10-Step KYB Onboarding Hub!
    if (vendor.isSuspended) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('حالة حساب المنشأة'),
          actions: [
            IconButton(onPressed: controller.logout, icon: const Icon(Icons.logout_rounded)),
          ],
        ),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: VendorSectionCard(
                title: 'الحساب موقوف مؤقتًا من الإدارة',
                subtitle: vendor.storeName,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    VendorAlertBanner(
                      severity: 'error',
                      title: 'سبب الإيقاف المسجل',
                      message: vendor.statusReason ?? 'يرجى التواصل مع فريق الامتثال والدعم لمراجعة حالة الحساب.',
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: controller.checkSession,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('إعادة التحقق من حالة الحساب'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return VendorOnboardingHubScreen(authController: controller);
  }
}
