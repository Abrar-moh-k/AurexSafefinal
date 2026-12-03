import 'package:flutter/material.dart';

import '../../../core/theme/app_responsive.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/delivery_ops_models.dart';

/// Dedicated Account Approval & Status Gate screen handling:
/// `pending`, `documents_required`, `rejected`, and `suspended`.
class DeliveryAccountGateScreen extends StatelessWidget {
  const DeliveryAccountGateScreen({
    super.key,
    required this.status,
    this.approvalStatus,
    this.reason,
    required this.onRefresh,
    required this.onLogout,
  });

  final String status;
  final DeliveryAccountApprovalStatus? approvalStatus;
  final String? reason;
  final VoidCallback onRefresh;
  final VoidCallback onLogout;

  static const _docLabels = <String, String>{
    'national_id': 'بطاقة الهوية الوطنية',
    'driver_license': 'رخصة القيادة السارية',
    'vehicle_registration': 'استمارة تسجيل المركبة',
    'vehicle_insurance': 'وثيقة تأمين المركبة',
  };

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final effectiveReason = reason ?? approvalStatus?.reason;
    final appNumber = approvalStatus?.applicationNumber;
    final missingDocs = approvalStatus?.missingDocuments ?? const <String>[];

    final (IconData icon, Color fg, Color bg, String title, String subtitle) =
        switch (status) {
      'documents_required' => (
          Icons.folder_copy_outlined,
          tokens.info,
          tokens.infoSurface,
          'يلزم استكمال الوثائق المطلوبة',
          'بعض الوثائق الأساسية مطلوبة أو تحتاج تحديثًا قبل اعتماد حساب المندوب وبدء استقبال الطلبات.',
        ),
      'rejected' => (
          Icons.cancel_outlined,
          tokens.danger,
          tokens.dangerSurface,
          'تعذر اعتماد طلب التسجيل',
          'تمت مراجعة طلبك ولم يتم اعتماده حاليًا. راجع السبب الموضح أدناه أو تواصل مع فريق الدعم.',
        ),
      'suspended' => (
          Icons.pause_circle_outline_rounded,
          tokens.danger,
          tokens.dangerSurface,
          'الحساب موقوف مؤقتًا',
          'تم إيقاف حساب المندوب مؤقتًا من قبل الإدارة. يرجى مراجعة السبب والتواصل مع عمليات AurexSafe.',
        ),
      _ => (
          Icons.hourglass_top_rounded,
          tokens.warning,
          tokens.warningSurface,
          'طلبك قيد المراجعة الإدارية',
          'شكرًا لانضمامك إلى AurexSafe Delivery. يقوم فريق الامتثال بمراجعة بياناتك وإشعارك فور التفعيل.',
        ),
    };

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: ResponsiveContent(
            maxWidth: 520,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: AppSpacing.lg),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 78,
                            height: 78,
                            decoration: BoxDecoration(
                              color: bg,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Icon(icon, size: 40, color: fg),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          subtitle,
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(color: tokens.mutedText),
                        ),
                        if (appNumber != null && appNumber.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.md),
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            decoration: BoxDecoration(
                              color: tokens.surfaceSubtle,
                              borderRadius:
                                  BorderRadius.circular(AppSpacing.fieldRadius),
                            ),
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              spacing: 12,
                              runSpacing: 8,
                              children: [
                                Text('رقم الطلب المرجعي',
                                    style:
                                        Theme.of(context).textTheme.bodySmall),
                                SelectableText(
                                  appNumber,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (effectiveReason != null &&
                            effectiveReason.trim().isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.md),
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: bg,
                              borderRadius:
                                  BorderRadius.circular(AppSpacing.fieldRadius),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'ملاحظة الإدارة:',
                                  style: TextStyle(
                                      color: fg, fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 4),
                                Text(effectiveReason,
                                    style: TextStyle(color: fg)),
                              ],
                            ),
                          ),
                        ],
                        if (missingDocs.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.md),
                          Text('الوثائق المطلوب استكمالها:',
                              style: Theme.of(context).textTheme.titleSmall),
                          const SizedBox(height: AppSpacing.xs),
                          ...missingDocs.map(
                            (doc) => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                children: [
                                  Icon(Icons.description_outlined,
                                      size: 18, color: tokens.info),
                                  const SizedBox(width: 8),
                                  Expanded(child: Text(_docLabels[doc] ?? doc)),
                                ],
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.lg),
                        ElevatedButton.icon(
                          onPressed: onRefresh,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('تحديث حالة الحساب'),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        OutlinedButton.icon(
                          onPressed: onLogout,
                          icon: const Icon(Icons.logout_rounded),
                          label: const Text('العودة لتسجيل الدخول'),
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
    );
  }
}
