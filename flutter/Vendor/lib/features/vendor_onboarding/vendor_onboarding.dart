import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/app_async_state.dart';
import '../../core/widgets/vendor_ui_kit.dart';
import '../vendor_auth/controllers/vendor_auth_controller.dart';

class VendorOnboardingService {
  VendorOnboardingService({ApiClient? apiClient}) : _api = apiClient ?? ApiClient();
  final ApiClient _api;

  Future<Map<String, dynamic>> fetchStatus() async {
    final res = await _api.get(AppConstants.vendorOnboardingStatusPath);
    return _map(res['data']);
  }

  Future<Map<String, dynamic>> sendOtp(String channel) async {
    return _api.post(AppConstants.vendorOnboardingSendOtpPath, body: {'channel': channel});
  }

  Future<Map<String, dynamic>> verifyOtp(String channel, String code) async {
    final res = await _api.post(
      AppConstants.vendorOnboardingVerifyOtpPath,
      body: {'channel': channel, 'code': code.trim()},
    );
    return _map(res['data']);
  }

  Future<Map<String, dynamic>> saveBusinessType(Map<String, dynamic> body) async {
    final res = await _api.put(AppConstants.vendorOnboardingBusinessTypePath, body: body);
    return _map(res['data']);
  }

  Future<Map<String, dynamic>> saveBusinessInfo(Map<String, dynamic> body) async {
    final res = await _api.put(AppConstants.vendorOnboardingBusinessInfoPath, body: body);
    return _map(res['data']);
  }

  Future<Map<String, dynamic>> saveRepresentative(Map<String, dynamic> body) async {
    final res = await _api.put(AppConstants.vendorOnboardingRepresentativePath, body: body);
    return _map(res['data']);
  }

  Future<Map<String, dynamic>> uploadKybDocument({
    required String documentType,
    String? documentNumber,
    String? expiryDate,
    String? filePath,
    Uint8List? bytes,
    String? fileName,
  }) async {
    return _api.postMultipart(
      AppConstants.vendorOnboardingDocumentsPath,
      filePath: filePath,
      bytes: bytes,
      fileName: fileName,
      fields: {
        'document_type': documentType,
        if (documentNumber != null && documentNumber.trim().isNotEmpty) 'document_number': documentNumber.trim(),
        if (expiryDate != null && expiryDate.trim().isNotEmpty) 'expiry_date': expiryDate.trim(),
      },
    );
  }

  Future<void> deleteDocument(int id) async {
    await _api.delete('${AppConstants.vendorOnboardingDocumentsPath}/$id');
  }

  Future<String> uploadPublicAsset({String? filePath, Uint8List? bytes, String? fileName}) async {
    final res = await _api.postMultipart(
      AppConstants.vendorUploadsPath,
      filePath: filePath,
      bytes: bytes,
      fileName: fileName,
    );
    return _map(res['data'])['url']?.toString() ?? '';
  }

  Future<Map<String, dynamic>> saveStoreSetup(Map<String, dynamic> body) async {
    final res = await _api.put(AppConstants.vendorOnboardingStoreSetupPath, body: body);
    return _map(res['data']);
  }

  Future<Map<String, dynamic>> saveOperations(Map<String, dynamic> body) async {
    final res = await _api.put(AppConstants.vendorOnboardingOperationsPath, body: body);
    return _map(res['data']);
  }

  Future<Map<String, dynamic>> saveFinancial(Map<String, dynamic> body) async {
    final res = await _api.put(AppConstants.vendorOnboardingFinancialPath, body: body);
    return _map(res['data']);
  }

  Future<Map<String, dynamic>> submitApplication() async {
    final res = await _api.post(AppConstants.vendorOnboardingSubmitPath);
    return _map(res['data']);
  }

  static Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
}

class VendorOnboardingHubScreen extends StatefulWidget {
  const VendorOnboardingHubScreen({
    super.key,
    this.authController,
    this.embedded = false,
    this.initialStep = 0,
    this.title,
    this.restrictToStep = false,
  });

  final VendorAuthController? authController;
  final bool embedded;

  /// Step to open on. The [VendorOnboardingHubScreen] is the whole workflow;
  /// the named step screens (`VendorBusinessInfoScreen` …) are thin entries that
  /// jump straight to their step instead of duplicating the form logic.
  final int initialStep;

  /// Overrides the AppBar title when a step screen is opened standalone.
  final String? title;

  /// Keeps the user on their step: no horizontal step switcher, so a "Documents"
  /// screen cannot silently turn into the financial form.
  final bool restrictToStep;

  @override
  State<VendorOnboardingHubScreen> createState() => _VendorOnboardingHubScreenState();
}

class _VendorOnboardingHubScreenState extends State<VendorOnboardingHubScreen> {
  final VendorOnboardingService _service = VendorOnboardingService();

  bool _loading = true;
  bool _saving = false;
  String? _error;
  Map<String, dynamic> _data = <String, dynamic>{};
  late int _activeStep = widget.initialStep;

  // Step 0: Contact OTP
  final _emailOtpCtrl = TextEditingController();
  final _phoneOtpCtrl = TextEditingController();

  // Step 1: Business Type
  String _businessType = 'company';
  bool _offersProducts = true;
  bool _offersServices = true;

  // Step 2: Legal Business Info
  final _legalNameCtrl = TextEditingController();
  final _crCtrl = TextEditingController();
  final _crIssueCtrl = TextEditingController();
  final _crExpiryCtrl = TextEditingController();
  final _taxCtrl = TextEditingController();
  final _regionCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _streetCtrl = TextEditingController();
  final _nationalAddressCtrl = TextEditingController();

  // Step 3: Authorized Representative
  final _repNameCtrl = TextEditingController();
  final _repJobCtrl = TextEditingController();
  final _repIdCtrl = TextEditingController();
  final _repExpiryCtrl = TextEditingController();
  final _repPhoneCtrl = TextEditingController();
  final _repEmailCtrl = TextEditingController();
  bool _repSignatory = true;

  // Step 5: Store Setup
  final _storeNameCtrl = TextEditingController();
  final _storeDescCtrl = TextEditingController();
  final _supportEmailCtrl = TextEditingController();
  final _supportPhoneCtrl = TextEditingController();
  final _whatsappCtrl = TextEditingController();
  final _citiesCtrl = TextEditingController();
  String? _logoUrl;
  String? _bannerUrl;

  // Step 6: Operations & Policies
  final _prepHoursCtrl = TextEditingController(text: '24');
  final _warehouseCtrl = TextEditingController();
  final _returnPolicyCtrl = TextEditingController();
  final _warrantyPolicyCtrl = TextEditingController();
  final _cancelPolicyCtrl = TextEditingController();
  final _serviceSlaCtrl = TextEditingController(text: '24');
  final _installTermsCtrl = TextEditingController();

  // Step 7: Financial & IBAN
  final _bankNameCtrl = TextEditingController(text: 'مصرف الراجحي');
  final _beneficiaryCtrl = TextEditingController();
  final _ibanCtrl = TextEditingController();
  bool _termsAccepted = true;
  bool _kybDeclarationAccepted = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [
      _emailOtpCtrl,
      _phoneOtpCtrl,
      _legalNameCtrl,
      _crCtrl,
      _crIssueCtrl,
      _crExpiryCtrl,
      _taxCtrl,
      _regionCtrl,
      _cityCtrl,
      _streetCtrl,
      _nationalAddressCtrl,
      _repNameCtrl,
      _repJobCtrl,
      _repIdCtrl,
      _repExpiryCtrl,
      _repPhoneCtrl,
      _repEmailCtrl,
      _storeNameCtrl,
      _storeDescCtrl,
      _supportEmailCtrl,
      _supportPhoneCtrl,
      _whatsappCtrl,
      _citiesCtrl,
      _prepHoursCtrl,
      _warehouseCtrl,
      _returnPolicyCtrl,
      _warrantyPolicyCtrl,
      _cancelPolicyCtrl,
      _serviceSlaCtrl,
      _installTermsCtrl,
      _bankNameCtrl,
      _beneficiaryCtrl,
      _ibanCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _m(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final status = await _service.fetchStatus();
      _hydrate(status);
      if (mounted) setState(() => _loading = false);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.detailedMessage;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'تعذر تحميل ملف التوثيق التجاري.';
          _loading = false;
        });
      }
    }
  }

  void _hydrate(Map<String, dynamic> payload) {
    _data = payload;
    final v = _m(payload['vendor']);
    final user = _m(payload['user']);
    final rep = _m(payload['representative']);
    final bank = _m(payload['bank_account']);

    _businessType = v['business_type']?.toString() ?? 'company';
    _offersProducts = v['offers_products'] is bool ? v['offers_products'] as bool : true;
    _offersServices = v['offers_services'] is bool ? v['offers_services'] as bool : false;

    _legalNameCtrl.text = v['legal_business_name']?.toString() ?? '';
    _crCtrl.text = v['commercial_registration_number']?.toString() ?? '';
    _crIssueCtrl.text = v['cr_issue_date']?.toString() ?? '';
    _crExpiryCtrl.text = v['cr_expiry_date']?.toString() ?? '';
    _taxCtrl.text = v['tax_number']?.toString() ?? '';
    _regionCtrl.text = v['region']?.toString() ?? '';
    _cityCtrl.text = v['city']?.toString() ?? '';
    _streetCtrl.text = v['street_address']?.toString() ?? '';
    _nationalAddressCtrl.text = v['national_address_code']?.toString() ?? '';

    _repNameCtrl.text = rep['full_name']?.toString() ?? user['name']?.toString() ?? '';
    _repJobCtrl.text = rep['job_title']?.toString() ?? 'المدير المفوض';
    _repIdCtrl.text = rep['national_id_or_iqama']?.toString() ?? '';
    _repExpiryCtrl.text = rep['id_expiry_date']?.toString() ?? '';
    _repPhoneCtrl.text = rep['phone']?.toString() ?? user['phone']?.toString() ?? '';
    _repEmailCtrl.text = rep['email']?.toString() ?? user['email']?.toString() ?? '';
    _repSignatory = rep['is_signatory'] is bool ? rep['is_signatory'] as bool : true;

    _storeNameCtrl.text = v['store_name']?.toString() ?? '';
    _storeDescCtrl.text = v['store_description']?.toString() ?? '';
    _supportEmailCtrl.text = v['support_email']?.toString() ?? user['email']?.toString() ?? '';
    _supportPhoneCtrl.text = v['support_phone']?.toString() ?? user['phone']?.toString() ?? '';
    _whatsappCtrl.text = v['whatsapp_phone']?.toString() ?? '';
    final cities = v['covered_cities'];
    _citiesCtrl.text = cities is List ? cities.join('، ') : 'الرياض، جدة، الدمام';
    _logoUrl = v['logo_url']?.toString();
    _bannerUrl = v['banner_url']?.toString();

    _prepHoursCtrl.text = (v['order_preparation_hours'] ?? 24).toString();
    _warehouseCtrl.text = v['warehouse_address']?.toString() ?? '';
    _returnPolicyCtrl.text = v['return_policy_ar']?.toString().isNotEmpty == true
        ? v['return_policy_ar'].toString()
        : 'يُقبل استرجاع المنتجات بحالتها الأصلية خلال 14 يومًا من تاريخ الاستلام.';
    _warrantyPolicyCtrl.text = v['warranty_policy_ar']?.toString().isNotEmpty == true
        ? v['warranty_policy_ar'].toString()
        : 'ضمان الوكيل المعتمد لمدة 24 شهرًا ضد عيوب التصنيع.';
    _cancelPolicyCtrl.text = v['cancellation_policy_ar']?.toString().isNotEmpty == true
        ? v['cancellation_policy_ar'].toString()
        : 'يمكن إلغاء الطلب مجانًا قبل تسليمه لمندوب التوصيل.';
    _serviceSlaCtrl.text = (v['service_sla_hours'] ?? 24).toString();
    _installTermsCtrl.text = v['installation_terms_ar']?.toString() ?? 'تشمل الخدمة فحص الموقع والتشغيل التجريبي.';

    if (bank.isNotEmpty) {
      _bankNameCtrl.text = bank['bank_name']?.toString() ?? 'مصرف الراجحي';
      _beneficiaryCtrl.text = bank['beneficiary_name']?.toString() ?? '';
    } else if (_beneficiaryCtrl.text.isEmpty) {
      _beneficiaryCtrl.text = _legalNameCtrl.text.isNotEmpty ? _legalNameCtrl.text : _storeNameCtrl.text;
    }
  }

  void _toast(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? const Color(AppColors.error) : const Color(AppColors.deepIndigo),
      ),
    );
  }

  Future<void> _runAction(Future<Map<String, dynamic>> Function() fn, String successMsg, {int? nextStep}) async {
    setState(() => _saving = true);
    try {
      final updated = await fn();
      if (updated.isNotEmpty) {
        setState(() {
          _hydrate(updated);
          if (nextStep != null) _activeStep = nextStep;
        });
      }
      _toast(successMsg);
    } on ApiException catch (e) {
      _toast(e.detailedMessage, isError: true);
    } catch (_) {
      _toast('تعذر تنفيذ العملية، يرجى المحاولة مرة أخرى.', isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickAndUploadKybDoc(String docType, String title, bool requiresExpiry) async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty || !mounted) return;
    final file = picked.files.first;

    final numCtrl = TextEditingController();
    final expCtrl = TextEditingController(text: requiresExpiry ? '2028-12-31' : '');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('رفع وثيقة: $title'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('الملف المختار: ${file.name}', style: const TextStyle(fontSize: 12.5)),
              const SizedBox(height: 12),
              TextField(
                controller: numCtrl,
                decoration: const InputDecoration(labelText: 'رقم الوثيقة / الشهادة (اختياري)'),
              ),
              if (requiresExpiry) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: expCtrl,
                  decoration: const InputDecoration(
                    labelText: 'تاريخ انتهاء الوثيقة (YYYY-MM-DD)',
                    hintText: '2028-12-31',
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('رفع وحفظ')),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _saving = true);
    try {
      await _service.uploadKybDocument(
        documentType: docType,
        documentNumber: numCtrl.text,
        expiryDate: requiresExpiry ? expCtrl.text : null,
        filePath: file.path,
        bytes: file.bytes,
        fileName: file.name,
      );
      final refreshed = await _service.fetchStatus();
      setState(() => _hydrate(refreshed));
      _toast('تم رفع الوثيقة وحفظها في خزنة التوثيق الآمنة.');
    } on ApiException catch (e) {
      _toast(e.detailedMessage, isError: true);
    } finally {
      numCtrl.dispose();
      expCtrl.dispose();
      if (mounted) setState(() => _saving = false);
    }
  }

  static const _steps = <(String, IconData)>[
    ('التحقق من التواصل', Icons.mark_email_read_outlined),
    ('نوع الكيان والنشاط', Icons.domain_rounded),
    ('البيانات القانونية', Icons.gavel_rounded),
    ('الممثل النظامي', Icons.badge_outlined),
    ('خزنة الوثائق (KYB)', Icons.folder_special_outlined),
    ('الهوية التجارية', Icons.storefront_outlined),
    ('السياسات والتشغيل', Icons.local_shipping_outlined),
    ('الحساب البنكي IBAN', Icons.account_balance_outlined),
    ('الإرسال والمراجعة', Icons.verified_user_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return widget.embedded
          ? const AppLoadingState(message: 'جارٍ تحميل ملف التوثيق التجاري...')
          : const Scaffold(body: AppLoadingState(message: 'جارٍ تحميل مركز التوثيق والاعتماد التجاري...'));
    }
    if (_error != null) {
      final err = AppErrorState(message: _error!, onRetry: _load);
      return widget.embedded ? err : Scaffold(body: err);
    }

    final vendor = _m(_data['vendor']);
    final progress = _m(_data['progress']);
    final percentage = (progress['percentage'] is num ? (progress['percentage'] as num).toInt() : 0).clamp(0, 100);
    final onboardingStatus = vendor['onboarding_status']?.toString() ?? 'draft';
    final additionalNotes = vendor['additional_info_notes']?.toString();
    final statusReason = vendor['status_reason']?.toString();

    final content = RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 980),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  VendorExecutiveHeader(
                    badgeText: 'بوابة التوثيق التجاري الموحدة • KYB Compliance',
                    title: vendor['store_name']?.toString().isNotEmpty == true
                        ? vendor['store_name'].toString()
                        : 'استكمال اعتماد وتوثيق المنشأة',
                    subtitle:
                        'استكمل بيانات الكيان القانوني، الوثائق الرسمية، والآيبان البنكي لتفعيل البيع وسحب الأرباح بأمان.',
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          Text(
                            '$percentage%',
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Text('نسبة الاكتمال', style: TextStyle(color: Colors.white70, fontSize: 11)),
                        ],
                      ),
                    ),
                    bottom: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: percentage / 100,
                            minHeight: 8,
                            backgroundColor: Colors.white24,
                            color: const Color(AppColors.goldAccent),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            VendorStatusBadge(status: onboardingStatus),
                            if (!widget.embedded && widget.authController != null)
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  backgroundColor: Colors.white.withOpacity(0.12),
                                  side: const BorderSide(color: Colors.white30),
                                  minimumSize: const Size(44, 36),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                ),
                                onPressed: () => widget.authController!.checkSession(),
                                icon: const Icon(Icons.sync_rounded, size: 16),
                                label: const Text('تحديث حالة الاعتماد', style: TextStyle(fontSize: 12)),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if ((additionalNotes != null && additionalNotes.isNotEmpty) ||
                      (statusReason != null && statusReason.isNotEmpty)) ...[
                    const SizedBox(height: 14),
                    VendorAlertBanner(
                      severity: onboardingStatus == 'rejected' || onboardingStatus == 'suspended' ? 'error' : 'warning',
                      title: 'ملاحظات فريق الاعتماد والامتثال',
                      message: additionalNotes?.isNotEmpty == true ? additionalNotes! : statusReason!,
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (!widget.restrictToStep)
                  SizedBox(
                    height: 46,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _steps.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final selected = _activeStep == idx;
                        return ChoiceChip(
                          selected: selected,
                          onSelected: (_) => setState(() => _activeStep = idx),
                          avatar: Icon(
                            _steps[idx].$2,
                            size: 16,
                            color: selected ? const Color(AppColors.electricViolet) : const Color(AppColors.textSecondary),
                          ),
                          label: Text('${idx + 1}. ${_steps[idx].$1}'),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildActiveStep(),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    if (widget.embedded) return content;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title ?? 'مركز التوثيق والاعتماد التجاري'),
        actions: [
          IconButton(onPressed: _load, tooltip: 'تحديث', icon: const Icon(Icons.refresh_rounded)),
          if (widget.authController != null)
            IconButton(
              onPressed: widget.authController!.logout,
              tooltip: 'تسجيل الخروج',
              icon: const Icon(Icons.logout_rounded),
            ),
        ],
      ),
      body: content,
    );
  }

  Widget _buildActiveStep() {
    return switch (_activeStep) {
      0 => _buildContactStep(),
      1 => _buildEntityTypeStep(),
      2 => _buildLegalInfoStep(),
      3 => _buildRepresentativeStep(),
      4 => _buildDocumentsVaultStep(),
      5 => _buildStoreSetupStep(),
      6 => _buildOperationsStep(),
      7 => _buildFinancialStep(),
      _ => _buildReviewAndSubmitStep(),
    };
  }

  Widget _buildContactStep() {
    final user = _m(_data['user']);
    final emailOk = user['email_verified'] == true;
    final phoneOk = user['phone_verified'] == true;

    return VendorSectionCard(
      title: '1. التحقق من البريد الإلكتروني ورقم الجوال',
      subtitle: 'يضمن حماية الحساب واستلام إشعارات الطلبات ورموز التسويات المالية.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _otpChannelCard(
            label: 'البريد الإلكتروني الرسمي',
            target: user['email']?.toString() ?? '',
            verified: emailOk,
            channel: 'email',
            ctrl: _emailOtpCtrl,
          ),
          const SizedBox(height: 14),
          _otpChannelCard(
            label: 'رقم الجوال المعتمد',
            target: user['phone']?.toString() ?? '',
            verified: phoneOk,
            channel: 'phone',
            ctrl: _phoneOtpCtrl,
          ),
          const SizedBox(height: 16),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: ElevatedButton.icon(
              onPressed: () => setState(() => _activeStep = 1),
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('التالي: نوع الكيان والنشاط'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _otpChannelCard({
    required String label,
    required String target,
    required bool verified,
    required String channel,
    required TextEditingController ctrl,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(AppColors.warmCanvas),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(AppColors.hairlineBorder)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(target, style: const TextStyle(fontFamily: 'Poppins', fontSize: 12.5)),
                  ],
                ),
              ),
              VendorStatusBadge(status: verified ? 'verified' : 'pending_verification'),
            ],
          ),
          if (!verified) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: _saving
                      ? null
                      : () async {
                          setState(() => _saving = true);
                          try {
                            final res = await _service.sendOtp(channel);
                            final devOtp = _m(res['data'])['dev_otp_preview']?.toString();
                            if (devOtp != null && devOtp.isNotEmpty) {
                              ctrl.text = devOtp;
                            }
                            _toast(res['message']?.toString() ?? 'تم إرسال رمز التحقق.');
                          } on ApiException catch (e) {
                            _toast(e.detailedMessage, isError: true);
                          } finally {
                            if (mounted) setState(() => _saving = false);
                          }
                        },
                  child: const Text('إرسال رمز OTP'),
                ),
                SizedBox(
                  width: 160,
                  child: TextField(
                    controller: ctrl,
                    maxLength: 6,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(counterText: '', hintText: 'رمز 6 أرقام'),
                  ),
                ),
                ElevatedButton(
                  onPressed: _saving
                      ? null
                      : () => _runAction(
                            () => _service.verifyOtp(channel, ctrl.text),
                            'تم التحقق بنجاح.',
                          ),
                  child: const Text('تأكيد الرمز'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEntityTypeStep() {
    const tiers = <(String, String, String)>[
      ('company', 'شركة تجارية / صناعية', 'بيع المنتجات وتقديم عقود التركيب والصيانة والمناقصات (RFQ).'),
      ('establishment', 'مؤسسة تجارية', 'توريد معدات السلامة وخدمات الصيانة الميدانية.'),
      ('engineering_office', 'مكتب استشارات هندسية للسلامة', 'مخططات السلامة، الفحص الفني، وتقارير الدفاع المدني.'),
      ('individual_technician', 'فني سلامة مستقل (وثيقة عمل حر)', 'خدمات الفحص والتركيب والصيانة الميدانية.'),
    ];

    return VendorSectionCard(
      title: '2. نوع الكيان القانوني ونطاق التوريد',
      subtitle: 'تُحدّد المنصة الوثائق الإلزامية وصلاحيات الكتالوج تلقائيًا بناءً على نوع منشأتك.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final tier in tiers) ...[
            RadioListTile<String>(
              value: tier.$1,
              groupValue: _businessType,
              onChanged: (v) {
                if (v == null) return;
                setState(() {
                  _businessType = v;
                  if (v == 'engineering_office' || v == 'individual_technician') {
                    _offersProducts = false;
                    _offersServices = true;
                  }
                });
              },
              title: Text(tier.$2, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(tier.$3, style: const TextStyle(fontSize: 12.5)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            const SizedBox(height: 6),
          ],
          const Divider(height: 24),
          SwitchListTile(
            value: _offersProducts,
            onChanged: (_businessType == 'engineering_office' || _businessType == 'individual_technician')
                ? null
                : (v) => setState(() => _offersProducts = v),
            title: const Text('بيع وتوريد منتجات ومعدات السلامة'),
            subtitle: const Text('يتيح إضافة المنتجات، إدارة المستودعات، وعروض أسعار التوريد.'),
          ),
          SwitchListTile(
            value: _offersServices,
            onChanged: (v) => setState(() => _offersServices = v),
            title: const Text('تقديم خدمات هندسية / تركيب وصيانة ميدانية'),
            subtitle: const Text('يتيح استقبال طلبات المعاينة والتركيب وإصدار تقارير الزيارة الفنية.'),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: _saving
                ? null
                : () => _runAction(
                      () => _service.saveBusinessType({
                        'business_type': _businessType,
                        'offers_products': _offersProducts,
                        'offers_services': _offersServices,
                      }),
                      'تم حفظ نوع الكيان وتحديث قائمة الوثائق المطلوبة.',
                      nextStep: 2,
                    ),
            child: const Text('حفظ والمتابعة للبيانات القانونية'),
          ),
        ],
      ),
    );
  }

  Widget _buildLegalInfoStep() {
    final isFreelancer = _businessType == 'individual_technician';
    return VendorSectionCard(
      title: '3. البيانات القانونية والعنوان الوطني',
      subtitle: 'تُطابق هذه البيانات مع السجل التجاري وشهادة ضريبة القيمة المضافة.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _legalNameCtrl,
            decoration: const InputDecoration(labelText: 'الاسم القانوني الرسمي للمنشأة / الممارس *'),
          ),
          const SizedBox(height: 12),
          VendorResponsiveGrid(
            mobileColumns: 1,
            tabletColumns: 2,
            desktopColumns: 2,
            children: [
              TextField(
                controller: _crCtrl,
                decoration: InputDecoration(
                  labelText: isFreelancer ? 'رقم وثيقة العمل الحر *' : 'رقم السجل التجاري / الترخيص *',
                ),
              ),
              TextField(
                controller: _taxCtrl,
                decoration: const InputDecoration(labelText: 'الرقم الضريبي (15 رقمًا - إن وجد)'),
              ),
              TextField(
                controller: _crIssueCtrl,
                decoration: const InputDecoration(labelText: 'تاريخ الإصدار (YYYY-MM-DD)'),
              ),
              TextField(
                controller: _crExpiryCtrl,
                decoration: const InputDecoration(labelText: 'تاريخ الانتهاء (YYYY-MM-DD)'),
              ),
              TextField(
                controller: _regionCtrl,
                decoration: const InputDecoration(labelText: 'المنطقة الإدارية *'),
              ),
              TextField(
                controller: _cityCtrl,
                decoration: const InputDecoration(labelText: 'المدينة الرئيسية *'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _streetCtrl,
            decoration: const InputDecoration(labelText: 'العنوان التفصيلي (الحي / الشارع / رقم المبنى) *'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _nationalAddressCtrl,
            decoration: const InputDecoration(labelText: 'الرمز المختصر للعنوان الوطني (مثال: RRRD2929)'),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _saving
                ? null
                : () => _runAction(
                      () => _service.saveBusinessInfo({
                        'legal_business_name': _legalNameCtrl.text.trim(),
                        'commercial_registration_number': _crCtrl.text.trim(),
                        if (_crIssueCtrl.text.trim().isNotEmpty) 'cr_issue_date': _crIssueCtrl.text.trim(),
                        if (_crExpiryCtrl.text.trim().isNotEmpty) 'cr_expiry_date': _crExpiryCtrl.text.trim(),
                        if (_taxCtrl.text.trim().isNotEmpty) 'tax_number': _taxCtrl.text.trim(),
                        'country': 'SA',
                        'region': _regionCtrl.text.trim(),
                        'city': _cityCtrl.text.trim(),
                        'street_address': _streetCtrl.text.trim(),
                        'national_address_code': _nationalAddressCtrl.text.trim(),
                      }),
                      'تم حفظ البيانات القانونية للمنشأة.',
                      nextStep: 3,
                    ),
            child: const Text('حفظ والمتابعة لبيانات الممثل النظامي'),
          ),
        ],
      ),
    );
  }

  Widget _buildRepresentativeStep() {
    return VendorSectionCard(
      title: '4. بيانات الممثل النظامي / المفوض بالتوقيع',
      subtitle: 'الشخص المخوّل قانونيًا بتمثيل المنشأة أمام منصة AurexSafe.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VendorResponsiveGrid(
            mobileColumns: 1,
            tabletColumns: 2,
            desktopColumns: 2,
            children: [
              TextField(controller: _repNameCtrl, decoration: const InputDecoration(labelText: 'الاسم الرباعي *')),
              TextField(controller: _repJobCtrl, decoration: const InputDecoration(labelText: 'المسمى الوظيفي *')),
              TextField(
                controller: _repIdCtrl,
                decoration: const InputDecoration(labelText: 'رقم الهوية الوطنية / الإقامة *'),
              ),
              TextField(
                controller: _repExpiryCtrl,
                decoration: const InputDecoration(labelText: 'تاريخ انتهاء الهوية (YYYY-MM-DD)'),
              ),
              TextField(controller: _repPhoneCtrl, decoration: const InputDecoration(labelText: 'رقم الجوال المباشر *')),
              TextField(controller: _repEmailCtrl, decoration: const InputDecoration(labelText: 'البريد الرسمي *')),
            ],
          ),
          SwitchListTile(
            value: _repSignatory,
            onChanged: (v) => setState(() => _repSignatory = v),
            title: const Text('مفوّض بالتوقيع المباشر في السجل التجاري'),
            subtitle: const Text('في حال عدم التفويض المباشر، يُرفع خطاب تفويض مصدّق في خزنة الوثائق.'),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: _saving
                ? null
                : () => _runAction(
                      () => _service.saveRepresentative({
                        'full_name': _repNameCtrl.text.trim(),
                        'job_title': _repJobCtrl.text.trim(),
                        'national_id_or_iqama': _repIdCtrl.text.trim(),
                        if (_repExpiryCtrl.text.trim().isNotEmpty) 'id_expiry_date': _repExpiryCtrl.text.trim(),
                        'phone': _repPhoneCtrl.text.trim(),
                        'email': _repEmailCtrl.text.trim(),
                        'is_signatory': _repSignatory,
                      }),
                      'تم حفظ بيانات الممثل النظامي.',
                      nextStep: 4,
                    ),
            child: const Text('حفظ والمتابعة لخزنة الوثائق الرسمية'),
          ),
        ],
      ),
    );
  }

  Widget _buildDocumentsVaultStep() {
    final reqs = (_data['required_documents'] is List ? _data['required_documents'] as List : const <dynamic>[])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final uploaded = (_data['documents'] is List ? _data['documents'] as List : const <dynamic>[])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    final byType = <String, Map<String, dynamic>>{
      for (final doc in uploaded) (doc['document_type']?.toString() ?? ''): doc,
    };

    return VendorSectionCard(
      title: '5. خزنة الوثائق الرسمية (Private KYB Vault)',
      subtitle: 'تُحفظ الوثائق في مساحة مشفرة وخاصة لا يمكن الوصول إليها عبر روابط عامة.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final req in reqs) ...[
            Builder(
              builder: (_) {
                final type = req['type']?.toString() ?? '';
                final title = req['title_ar']?.toString() ?? type;
                final mandatory = req['mandatory'] == true;
                final requiresExpiry = req['requires_expiry'] == true;
                final doc = byType[type];

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(AppColors.warmCanvas),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(AppColors.hairlineBorder)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            doc != null ? Icons.description_rounded : Icons.upload_file_rounded,
                            color: doc != null
                                ? const Color(AppColors.success)
                                : const Color(AppColors.electricViolet),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$title ${mandatory ? "(إلزامية)" : "(اختيارية)"}',
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                                if (doc != null)
                                  Text(
                                    '${doc['original_name'] ?? ''} ${doc['expiry_date'] != null ? "• تنتهي: ${doc['expiry_date']}" : ""}',
                                    style: const TextStyle(fontSize: 12, color: Color(AppColors.textSecondary)),
                                  ),
                              ],
                            ),
                          ),
                          if (doc != null)
                            VendorStatusBadge(status: doc['verification_status']?.toString() ?? 'pending'),
                        ],
                      ),
                      if (doc != null &&
                          doc['rejection_reason'] != null &&
                          doc['rejection_reason'].toString().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          'سبب الملاحظة/الرفض: ${doc['rejection_reason']}',
                          style: const TextStyle(color: Color(AppColors.error), fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _saving ? null : () => _pickAndUploadKybDoc(type, title, requiresExpiry),
                            icon: const Icon(Icons.cloud_upload_outlined, size: 17),
                            label: Text(doc == null ? 'رفع الوثيقة (PDF/صورة)' : 'استبدال بنسخة أحدث'),
                          ),
                          if (doc != null && doc['verification_status'] != 'approved')
                            TextButton.icon(
                              onPressed: _saving
                                  ? null
                                  : () async {
                                      await _service.deleteDocument((doc['id'] as num).toInt());
                                      await _load();
                                    },
                              icon: const Icon(Icons.delete_outline_rounded, size: 17, color: Color(AppColors.error)),
                              label: const Text('حذف', style: TextStyle(color: Color(AppColors.error))),
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: ElevatedButton.icon(
              onPressed: () => setState(() => _activeStep = 5),
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('التالي: إعداد الهوية التجارية للمتجر'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStoreSetupStep() {
    return VendorSectionCard(
      title: '6. إعداد الهوية التجارية للمتجر',
      subtitle: 'تظهر هذه البيانات للعملاء والمنشآت في صفحة متجرك العام على AurexSafe.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(controller: _storeNameCtrl, decoration: const InputDecoration(labelText: 'الاسم التجاري للمتجر *')),
          const SizedBox(height: 12),
          TextField(
            controller: _storeDescCtrl,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'نبذة احترافية عن تخصص المتجر وخبراته *'),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              OutlinedButton.icon(
                onPressed: _saving
                    ? null
                    : () async {
                        final res = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
                        if (res == null || res.files.isEmpty) return;
                        final f = res.files.first;
                        final url = await _service.uploadPublicAsset(
                          filePath: f.path,
                          bytes: f.bytes,
                          fileName: f.name,
                        );
                        setState(() => _logoUrl = url);
                        _toast('تم رفع شعار المتجر.');
                      },
                icon: const Icon(Icons.image_outlined, size: 18),
                label: Text(_logoUrl != null && _logoUrl!.isNotEmpty ? 'تم رفع الشعار ✓' : 'رفع شعار المتجر'),
              ),
              OutlinedButton.icon(
                onPressed: _saving
                    ? null
                    : () async {
                        final res = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
                        if (res == null || res.files.isEmpty) return;
                        final f = res.files.first;
                        final url = await _service.uploadPublicAsset(
                          filePath: f.path,
                          bytes: f.bytes,
                          fileName: f.name,
                        );
                        setState(() => _bannerUrl = url);
                        _toast('تم رفع الغلاف البصري.');
                      },
                icon: const Icon(Icons.panorama_outlined, size: 18),
                label: Text(_bannerUrl != null && _bannerUrl!.isNotEmpty ? 'تم رفع الغلاف ✓' : 'رفع غلاف المتجر'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          VendorResponsiveGrid(
            mobileColumns: 1,
            tabletColumns: 2,
            desktopColumns: 2,
            children: [
              TextField(controller: _supportEmailCtrl, decoration: const InputDecoration(labelText: 'بريد خدمة العملاء *')),
              TextField(controller: _supportPhoneCtrl, decoration: const InputDecoration(labelText: 'هاتف خدمة العملاء *')),
              TextField(controller: _whatsappCtrl, decoration: const InputDecoration(labelText: 'رقم واتساب الأعمال')),
              TextField(
                controller: _citiesCtrl,
                decoration: const InputDecoration(labelText: 'المدن المغطاة (مفصولة بفاصلة)'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _saving
                ? null
                : () {
                    final cities = _citiesCtrl.text
                        .split(RegExp(r'[،,]'))
                        .map((s) => s.trim())
                        .where((s) => s.isNotEmpty)
                        .toList();
                    _runAction(
                      () => _service.saveStoreSetup({
                        'store_name': _storeNameCtrl.text.trim(),
                        'store_description': _storeDescCtrl.text.trim(),
                        if (_logoUrl != null) 'logo_url': _logoUrl,
                        if (_bannerUrl != null) 'banner_url': _bannerUrl,
                        'support_email': _supportEmailCtrl.text.trim(),
                        'support_phone': _supportPhoneCtrl.text.trim(),
                        'whatsapp_phone': _whatsappCtrl.text.trim(),
                        'covered_cities': cities,
                      }),
                      'تم حفظ إعدادات الهوية التجارية.',
                      nextStep: 6,
                    );
                  },
            child: const Text('حفظ والمتابعة للسياسات والتشغيل'),
          ),
        ],
      ),
    );
  }

  Widget _buildOperationsStep() {
    return VendorSectionCard(
      title: '7. القدرة التشغيلية وسياسات الضمان والاسترجاع',
      subtitle: 'تُعرض سياساتك بوضوح للعملاء قبل الشراء لضمان الشفافية وتقليل النزاعات.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_offersProducts) ...[
            VendorResponsiveGrid(
              mobileColumns: 1,
              tabletColumns: 2,
              desktopColumns: 2,
              children: [
                TextField(
                  controller: _prepHoursCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'مهلة تجهيز الطلب للشحن (بالساعات) *'),
                ),
                TextField(
                  controller: _warehouseCtrl,
                  decoration: const InputDecoration(labelText: 'عنوان المستودع الرئيسي لاستلام المندوبين *'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _returnPolicyCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'سياسة الاسترجاع والاستبدال *'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _warrantyPolicyCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'سياسة الضمان والصيانة *'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _cancelPolicyCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'سياسة إلغاء الطلبات'),
            ),
          ],
          if (_offersServices) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _serviceSlaCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'زمن الاستجابة الميدانية لطلبات الخدمة (بالساعات) *'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _installTermsCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'شروط المعاينة والتركيب الميداني'),
            ),
          ],
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _saving
                ? null
                : () => _runAction(
                      () => _service.saveOperations({
                        if (_offersProducts) 'order_preparation_hours': int.tryParse(_prepHoursCtrl.text) ?? 24,
                        if (_offersProducts) 'warehouse_address': _warehouseCtrl.text.trim(),
                        if (_offersProducts) 'return_policy_ar': _returnPolicyCtrl.text.trim(),
                        if (_offersProducts) 'warranty_policy_ar': _warrantyPolicyCtrl.text.trim(),
                        'cancellation_policy_ar': _cancelPolicyCtrl.text.trim(),
                        if (_offersServices) 'service_sla_hours': int.tryParse(_serviceSlaCtrl.text) ?? 24,
                        if (_offersServices) 'installation_terms_ar': _installTermsCtrl.text.trim(),
                      }),
                      'تم حفظ السياسات والقدرة التشغيلية.',
                      nextStep: 7,
                    ),
            child: const Text('حفظ والمتابعة للحساب البنكي (IBAN)'),
          ),
        ],
      ),
    );
  }

  Widget _buildFinancialStep() {
    final bank = _m(_data['bank_account']);
    return VendorSectionCard(
      title: '8. الحساب البنكي المعتمد للتسويات (IBAN) والإقرار القانوني',
      subtitle: 'يُشفّر رقم الآيبان تشفيرًا كاملًا في الخادم ولا يظهر إلا بشكل مقنّع بعد الحفظ.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (bank.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: const Color(AppColors.warmCanvas),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(AppColors.hairlineBorder)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.account_balance_rounded, color: Color(AppColors.executiveNavy)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${bank['bank_name']} • ${bank['iban_masked'] ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  VendorStatusBadge(status: bank['verification_status']?.toString() ?? 'pending'),
                ],
              ),
            ),
          ],
          TextField(controller: _bankNameCtrl, decoration: const InputDecoration(labelText: 'اسم البنك *')),
          const SizedBox(height: 12),
          TextField(
            controller: _beneficiaryCtrl,
            decoration: const InputDecoration(labelText: 'اسم المستفيد (مطابق للاسم التجاري/القانوني) *'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ibanCtrl,
            decoration: const InputDecoration(
              labelText: 'رقم الآيبان البنكي الكامل (IBAN) *',
              hintText: 'SA0000000000000000000000',
            ),
          ),
          const SizedBox(height: 10),
          CheckboxListTile(
            value: _termsAccepted,
            onChanged: (v) => setState(() => _termsAccepted = v ?? false),
            title: const Text('أوافق على اتفاقية التجار وسياسة العمولات والتسويات المالية في AurexSafe.'),
            controlAffinity: ListTileControlAffinity.leading,
          ),
          CheckboxListTile(
            value: _kybDeclarationAccepted,
            onChanged: (v) => setState(() => _kybDeclarationAccepted = v ?? false),
            title: const Text('أقر بصحة جميع الوثائق والبيانات القانونية المرفوعة وأتحمل المسؤولية النظامية عنها.'),
            controlAffinity: ListTileControlAffinity.leading,
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: _saving
                ? null
                : () => _runAction(
                      () => _service.saveFinancial({
                        'bank_name': _bankNameCtrl.text.trim(),
                        'beneficiary_name': _beneficiaryCtrl.text.trim(),
                        'iban': _ibanCtrl.text.replaceAll(' ', '').toUpperCase(),
                        'currency': 'SAR',
                        'terms_accepted': _termsAccepted,
                        'kyb_declaration_accepted': _kybDeclarationAccepted,
                      }),
                      'تم تشفير وحفظ بيانات الحساب البنكي والإقرار القانوني.',
                      nextStep: 8,
                    ),
            child: const Text('حفظ الحساب البنكي والانتقال للمراجعة النهائية'),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewAndSubmitStep() {
    final progress = _m(_data['progress']);
    final canSubmit = progress['can_submit'] == true;
    final missing = (progress['missing_items'] is List ? progress['missing_items'] as List : const <dynamic>[])
        .map((e) => e.toString())
        .toList();
    final checklist = (progress['steps'] is List ? progress['steps'] as List : const <dynamic>[])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    return VendorSectionCard(
      title: '9. المراجعة النهائية وإرسال ملف الاعتماد',
      subtitle: 'راجع قائمة التحقق التالية قبل إرسال الملف لفريق الاعتماد في AurexSafe.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final item in checklist)
            ListTile(
              dense: true,
              leading: Icon(
                item['completed'] == true ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                color: item['completed'] == true
                    ? const Color(AppColors.success)
                    : const Color(AppColors.warning),
              ),
              title: Text(item['label_ar']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          if (missing.isNotEmpty) ...[
            const SizedBox(height: 12),
            VendorAlertBanner(
              severity: 'warning',
              title: 'عناصر متبقية قبل الإرسال (${missing.length})',
              message: missing.join(' • '),
            ),
          ] else ...[
            const SizedBox(height: 12),
            const VendorAlertBanner(
              severity: 'success',
              title: 'ملف التوثيق مكتمل وجاهز للإرسال',
              message: 'استوفيت كافة المتطلبات القانونية والتشغيلية والمالية المطلوبة لاعتماد متجرك.',
            ),
          ],
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: (_saving || !canSubmit)
                ? null
                : () => _runAction(
                      () => _service.submitApplication(),
                      'تم إرسال ملف التوثيق التجاري بنجاح إلى فريق الاعتماد!',
                    ),
            icon: const Icon(Icons.send_rounded, size: 18),
            label: const Text('إرسال ملف المنشأة للاعتماد الرسمي'),
          ),
        ],
      ),
    );
  }
}
