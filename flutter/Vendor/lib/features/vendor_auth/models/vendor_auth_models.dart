import '../../auth/models/auth_user.dart';

class VendorAccount {
  const VendorAccount({
    required this.id,
    required this.storeName,
    required this.storeDescription,
    required this.businessType,
    required this.status,
    required this.statusReason,
    required this.logoUrl,
    required this.approvedAt,
    this.onboardingStatus = 'draft',
    this.completionPercentage = 0,
    this.onboardingStep = 1,
    this.offersProducts = true,
    this.offersServices = false,
  });

  final int? id;
  final String storeName;
  final String storeDescription;
  final String businessType;
  final String status;
  final String? statusReason;
  final String? logoUrl;
  final DateTime? approvedAt;
  final String onboardingStatus;
  final int completionPercentage;
  final int onboardingStep;
  final bool offersProducts;
  final bool offersServices;

  bool get isActive => status == 'active';
  bool get isPending => status == 'pending';
  bool get isRejected => status == 'rejected';
  bool get isSuspended => status == 'suspended' || status == 'blocked';

  factory VendorAccount.fromJson(Map<String, dynamic> json) {
    final rawStatus = json['status']?.toString() ?? 'pending';
    return VendorAccount(
      id: json['id'] is num ? (json['id'] as num).toInt() : null,
      storeName: json['store_name']?.toString() ?? '',
      storeDescription: json['store_description']?.toString() ?? '',
      businessType: json['business_type']?.toString() ?? 'company',
      status: rawStatus,
      statusReason: json['status_reason']?.toString(),
      logoUrl: json['logo_url']?.toString(),
      approvedAt: json['approved_at'] == null ? null : DateTime.tryParse(json['approved_at'].toString()),
      onboardingStatus: json['onboarding_status']?.toString() ?? (rawStatus == 'active' ? 'active' : 'draft'),
      completionPercentage: json['completion_percentage'] is num
          ? (json['completion_percentage'] as num).toInt()
          : (rawStatus == 'active' ? 100 : 15),
      onboardingStep: json['onboarding_step'] is num ? (json['onboarding_step'] as num).toInt() : 1,
      offersProducts: json['offers_products'] is bool ? json['offers_products'] as bool : true,
      offersServices: json['offers_services'] is bool ? json['offers_services'] as bool : false,
    );
  }

  String get statusLabel => switch (onboardingStatus) {
        'active' => 'الحساب نشط ومعتمد للتشغيل',
        'submitted' => 'تم إرسال ملف التوثيق للمراجعة',
        'under_review' => 'ملف التوثيق قيد الفحص من الإدارة',
        'additional_information_required' => 'مطلوب استكمال معلومات إضافية',
        'resubmission_required' => 'مطلوب إعادة رفع وثائق مرفوضة',
        'expired' => 'توجد وثيقة إلزامية منتهية الصلاحية',
        _ => switch (status) {
            'active' => 'تمت الموافقة — الحساب نشط',
            'pending' => 'يرجى استكمال ملف التوثيق التجاري (KYB)',
            'rejected' => 'تم رفض الطلب',
            'suspended' => 'الحساب موقوف مؤقتًا',
            'blocked' => 'الحساب محظور',
            _ => 'حالة الحساب: $status',
          },
      };
}

class VendorAuthSession {
  const VendorAuthSession({
    required this.user,
    required this.vendor,
    this.token,
    this.isOnboardingToken = false,
  });

  final AuthUser user;
  final VendorAccount vendor;
  final String? token;
  final bool isOnboardingToken;
}
