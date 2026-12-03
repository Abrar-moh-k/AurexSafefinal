import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_responsive.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/aurex_labeled_field.dart';
import '../../../services/delivery_service.dart';

/// Commercial-grade 5-step Driver Registration & Onboarding flow:
/// 1) Personal Information & Password
/// 2) Geographic Coverage (Country / Governorate / Area)
/// 3) Vehicle Details (Type, Plate, Make, Model, Year, Color)
/// 4) Required Documents Readiness Checklist
/// 5) Legal & Field Consents + Review & Submit
class DeliveryRegisterScreen extends StatefulWidget {
  const DeliveryRegisterScreen({super.key, required this.service});

  final DeliveryService service;

  @override
  State<DeliveryRegisterScreen> createState() => _DeliveryRegisterScreenState();
}

class _DeliveryRegisterScreenState extends State<DeliveryRegisterScreen> {
  final _step1Key = GlobalKey<FormState>();
  final _step2Key = GlobalKey<FormState>();
  final _step3Key = GlobalKey<FormState>();

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();

  final _country = TextEditingController(text: 'اليمن');
  final _city = TextEditingController(text: 'صنعاء');
  final _area = TextEditingController();

  String _vehicleType = 'motorcycle';
  final _vehicleNumber = TextEditingController();
  final _vehicleMake = TextEditingController();
  final _vehicleModel = TextEditingController();
  final _vehicleYear = TextEditingController();
  final _vehicleColor = TextEditingController();

  bool _acceptTerms = false;
  bool _acceptPrivacy = false;
  bool _acceptFieldPolicy = false;
  bool _obscurePassword = true;

  int _step = 0;
  bool _submitting = false;
  String? _error;

  static const _stepTitles = [
    'البيانات الشخصية',
    'نطاق العمل',
    'بيانات المركبة',
    'الوثائق المطلوبة',
    'الموافقات والإرسال',
  ];

  static const _vehicleOptions = <({String key, String label, IconData icon})>[
    (key: 'motorcycle', label: 'دراجة نارية', icon: Icons.two_wheeler_rounded),
    (key: 'car', label: 'سيارة', icon: Icons.directions_car_rounded),
    (key: 'van', label: 'فان توصيل', icon: Icons.airport_shuttle_rounded),
    (key: 'bicycle', label: 'دراجة هوائية', icon: Icons.pedal_bike_rounded),
    (key: 'truck', label: 'شاحنة صغيرة', icon: Icons.local_shipping_rounded),
  ];

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    _country.dispose();
    _city.dispose();
    _area.dispose();
    _vehicleNumber.dispose();
    _vehicleMake.dispose();
    _vehicleModel.dispose();
    _vehicleYear.dispose();
    _vehicleColor.dispose();
    super.dispose();
  }

  bool _validateCurrentStep() {
    setState(() => _error = null);
    if (_step == 0) return _step1Key.currentState?.validate() ?? false;
    if (_step == 1) return _step2Key.currentState?.validate() ?? false;
    if (_step == 2) return _step3Key.currentState?.validate() ?? false;
    if (_step == 4 &&
        (!_acceptTerms || !_acceptPrivacy || !_acceptFieldPolicy)) {
      setState(() => _error =
          'يرجى الموافقة على جميع الشروط والسياسات الميدانية لإرسال طلب الانضمام.');
      return false;
    }
    return true;
  }

  Future<void> _nextOrSubmit() async {
    if (!_validateCurrentStep()) return;
    if (_step < _stepTitles.length - 1) {
      setState(() => _step += 1);
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final result = await widget.service.register(
        name: _name.text,
        email: _email.text,
        phone: _phone.text,
        password: _password.text,
        country: _country.text,
        city: _city.text,
        area: _area.text,
        vehicleType: _vehicleType,
        vehicleNumber: _vehicleNumber.text,
        vehicleMake: _vehicleMake.text,
        vehicleModel: _vehicleModel.text,
        vehicleYear: int.tryParse(_vehicleYear.text.trim()),
        vehicleColor: _vehicleColor.text,
        acceptTerms: _acceptTerms,
        acceptPrivacy: _acceptPrivacy,
        acceptFieldPolicy: _acceptFieldPolicy,
      );
      if (mounted) Navigator.of(context).pop(result);
    } catch (e) {
      if (mounted)
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('تسجيل مندوب توصيل جديد')),
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: ResponsiveContent(
            maxWidth: 640,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Step progress bar & indicator
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'الخطوة ${_step + 1} من ${_stepTitles.length}: ${_stepTitles[_step]}',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: tokens.accentChipBg,
                                borderRadius: BorderRadius.circular(
                                    AppSpacing.pillRadius),
                              ),
                              child: Text(
                                '${((_step + 1) / _stepTitles.length * 100).round()}%',
                                style: TextStyle(
                                  color: tokens.accentChipFg,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        ClipRRect(
                          borderRadius:
                              BorderRadius.circular(AppSpacing.pillRadius),
                          child: LinearProgressIndicator(
                            value: (_step + 1) / _stepTitles.length,
                            minHeight: 8,
                            backgroundColor: tokens.surfaceSubtle,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: tokens.dangerSurface,
                      borderRadius:
                          BorderRadius.circular(AppSpacing.fieldRadius),
                    ),
                    child: Text(
                      _error!,
                      style: TextStyle(
                          color: tokens.danger, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: _buildStepBody(context, tokens),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    if (_step > 0) ...[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _submitting
                              ? null
                              : () => setState(() => _step -= 1),
                          icon: const Icon(Icons.arrow_back_rounded, size: 18),
                          label: const Text('السابق'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                    ],
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: _submitting ? null : _nextOrSubmit,
                        child: _submitting
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2.5),
                              )
                            : Text(
                                _step == _stepTitles.length - 1
                                    ? 'إرسال طلب التسجيل'
                                    : 'متابعة',
                              ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepBody(BuildContext context, AppThemeTokens tokens) {
    switch (_step) {
      case 0:
        return Form(
          key: _step1Key,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AurexLabeledField(
                label: 'الاسم الكامل',
                controller: _name,
                hint: 'الاسم الثلاثي كما يظهر في الهوية',
                prefixIcon: Icons.badge_outlined,
                validator: (v) => (v == null || v.trim().length < 2)
                    ? 'أدخل الاسم الكامل'
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              AurexLabeledField(
                label: 'البريد الإلكتروني',
                controller: _email,
                hint: 'driver@example.com',
                keyboardType: TextInputType.emailAddress,
                prefixIcon: Icons.email_outlined,
                validator: (v) => (v == null || !v.contains('@'))
                    ? 'أدخل بريدًا إلكترونيًا صالحًا'
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              AurexLabeledField(
                label: 'رقم الهاتف',
                controller: _phone,
                hint: '777XXXXXX',
                keyboardType: TextInputType.phone,
                prefixIcon: Icons.phone_outlined,
                validator: (v) => (v == null || v.trim().length < 7)
                    ? 'أدخل رقم هاتف صالحًا'
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              AurexLabeledField(
                label: 'كلمة المرور',
                controller: _password,
                hint: '8 أحرف على الأقل',
                obscureText: _obscurePassword,
                prefixIcon: Icons.lock_outline_rounded,
                suffixIcon: IconButton(
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(_obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined),
                ),
                validator: (v) => (v == null || v.length < 8)
                    ? 'كلمة المرور يجب أن تكون 8 أحرف على الأقل'
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              AurexLabeledField(
                label: 'تأكيد كلمة المرور',
                controller: _confirmPassword,
                hint: 'أعد كتابة كلمة المرور',
                obscureText: _obscurePassword,
                prefixIcon: Icons.lock_reset_outlined,
                validator: (v) =>
                    v != _password.text ? 'كلمة المرور غير متطابقة' : null,
              ),
            ],
          ),
        );

      case 1:
        return Form(
          key: _step2Key,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AurexLabeledField(
                label: 'الدولة',
                controller: _country,
                hint: 'اليمن',
                prefixIcon: Icons.public_outlined,
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'أدخل الدولة' : null,
              ),
              const SizedBox(height: AppSpacing.md),
              AurexLabeledField(
                label: 'المدينة / المحافظة',
                controller: _city,
                hint: 'صنعاء، عدن، تعز...',
                prefixIcon: Icons.location_city_outlined,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'أدخل المدينة أو المحافظة'
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              AurexLabeledField(
                label: 'المنطقة / الحي المفضّل للعمل',
                controller: _area,
                hint: 'مثال: حدة، السبعين، التحرير',
                prefixIcon: Icons.map_outlined,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'أدخل منطقة العمل المفضلة'
                    : null,
              ),
            ],
          ),
        );

      case 2:
        return Form(
          key: _step3Key,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('نوع المركبة',
                  style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: _vehicleOptions.map((opt) {
                  final selected = _vehicleType == opt.key;
                  return ChoiceChip(
                    avatar: Icon(
                      opt.icon,
                      size: 16,
                      color: selected
                          ? AppColors.pureWhite
                          : AppColors.matteCharcoal,
                    ),
                    label: Text(opt.label),
                    selected: selected,
                    onSelected: (_) => setState(() => _vehicleType = opt.key),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.md),
              AurexLabeledField(
                label: 'رقم لوحة المركبة',
                controller: _vehicleNumber,
                hint: 'مثال: ص ن 4582',
                prefixIcon: Icons.confirmation_number_outlined,
                validator: (v) => (v == null || v.trim().length < 2)
                    ? 'أدخل رقم اللوحة'
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: AurexLabeledField(
                      label: 'الشركة المصنعة',
                      controller: _vehicleMake,
                      hint: 'Honda / Toyota',
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AurexLabeledField(
                      label: 'الموديل',
                      controller: _vehicleModel,
                      hint: 'CG125 / Corolla',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: AurexLabeledField(
                      label: 'سنة الصنع',
                      controller: _vehicleYear,
                      hint: '2024',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AurexLabeledField(
                      label: 'اللون',
                      controller: _vehicleColor,
                      hint: 'أبيض / أحمر',
                    ),
                  ),
                ],
              ),
            ],
          ),
        );

      case 3:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: tokens.infoSurface,
                borderRadius: BorderRadius.circular(AppSpacing.fieldRadius),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.folder_special_outlined, color: tokens.info),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'تتطلب سياسة الامتثال في AurexSafe رفع الوثائق الأساسية عبر مركز الوثائق بعد إنشاء الحساب لتفعيل المناوبات واستلام الطلبات.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const _DocumentChecklistTile(
              title: 'بطاقة الهوية الوطنية أو جواز السفر',
              subtitle: 'صورة واضحة سارية المفعول',
              icon: Icons.badge_outlined,
            ),
            const _DocumentChecklistTile(
              title: 'رخصة القيادة السارية',
              subtitle: 'مطابقة لنوع المركبة المسجّلة',
              icon: Icons.credit_card_outlined,
            ),
            const _DocumentChecklistTile(
              title: 'استمارة / تسجيل المركبة',
              subtitle: 'إثبات ملكية أو تفويض قيادة',
              icon: Icons.directions_car_outlined,
            ),
            const _DocumentChecklistTile(
              title: 'وثيقة التأمين (إن وُجدت)',
              subtitle: 'لرفع مستوى الاعتماد الميداني',
              icon: Icons.verified_user_outlined,
            ),
          ],
        );

      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: tokens.surfaceSubtle,
                borderRadius: BorderRadius.circular(AppSpacing.fieldRadius),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('ملخص الطلب قبل الإرسال',
                      style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.xs),
                  Text('الاسم: ${_name.text.trim()}'),
                  Text(
                      'الهاتف: ${_phone.text.trim()} • البريد: ${_email.text.trim()}'),
                  Text(
                      'النطاق: ${_country.text.trim()} - ${_city.text.trim()} (${_area.text.trim()})'),
                  Text(
                      'المركبة: $_vehicleType • لوحة ${_vehicleNumber.text.trim()}'),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            CheckboxListTile(
              value: _acceptTerms,
              onChanged: (v) => setState(() => _acceptTerms = v ?? false),
              contentPadding: EdgeInsets.zero,
              title: const Text('أوافق على شروط وأحكام مندوبي AurexSafe'),
            ),
            CheckboxListTile(
              value: _acceptPrivacy,
              onChanged: (v) => setState(() => _acceptPrivacy = v ?? false),
              contentPadding: EdgeInsets.zero,
              title: const Text(
                  'أوافق على سياسة الخصوصية ومعالجة بيانات الموقع أثناء المناوبة'),
            ),
            CheckboxListTile(
              value: _acceptFieldPolicy,
              onChanged: (v) => setState(() => _acceptFieldPolicy = v ?? false),
              contentPadding: EdgeInsets.zero,
              title: const Text(
                  'ألتزم بسياسة التسليم الآمن عبر رمز التحقق OTP رباعي الأرقام'),
            ),
          ],
        );
    }
  }
}

class _DocumentChecklistTile extends StatelessWidget {
  const _DocumentChecklistTile({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSpacing.fieldRadius),
        border: Border.all(color: tokens.borderSubtle),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: tokens.surfaceSubtle,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                Text(subtitle,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: tokens.mutedText)),
              ],
            ),
          ),
          Icon(Icons.check_circle_outline_rounded,
              color: tokens.success, size: 20),
        ],
      ),
    );
  }
}
