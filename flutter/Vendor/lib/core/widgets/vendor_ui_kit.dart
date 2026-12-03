import 'package:flutter/material.dart';

import '../constants/app_constants.dart';

class VendorResponsiveGrid extends StatelessWidget {
  const VendorResponsiveGrid({
    super.key,
    required this.children,
    this.mobileColumns = 1,
    this.smallMobileColumns = 1,
    this.tabletColumns = 2,
    this.desktopColumns = 4,
    this.spacing = 12,
    this.runSpacing = 12,
  });

  final List<Widget> children;
  final int smallMobileColumns;
  final int mobileColumns;
  final int tabletColumns;
  final int desktopColumns;
  final double spacing;
  final double runSpacing;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth.isFinite ? constraints.maxWidth : MediaQuery.sizeOf(context).width;
        final cols = maxW >= 1040
            ? desktopColumns
            : maxW >= 640
                ? tabletColumns
                : maxW >= 390
                    ? mobileColumns
                    : smallMobileColumns;

        if (cols <= 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) SizedBox(height: runSpacing),
                children[i],
              ],
            ],
          );
        }

        final itemWidth = ((maxW - (spacing * (cols - 1))) / cols).clamp(120.0, maxW);
        return Wrap(
          spacing: spacing,
          runSpacing: runSpacing,
          children: children.map((child) => SizedBox(width: itemWidth, child: child)).toList(),
        );
      },
    );
  }
}

class VendorExecutiveHeader extends StatelessWidget {
  const VendorExecutiveHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.badgeText,
    this.trailing,
    this.bottom,
  });

  final String title;
  final String subtitle;
  final String? badgeText;
  final Widget? trailing;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [
            Color(AppColors.deepIndigo),
            Color(AppColors.executiveNavy),
            Color(AppColors.electricViolet),
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        boxShadow: const [
          BoxShadow(color: Color(0x1F141146), blurRadius: 24, offset: Offset(0, 10)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (badgeText != null && badgeText!.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: Colors.white.withOpacity(0.22)),
                        ),
                        child: Text(
                          badgeText!,
                          style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.86),
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 12),
                trailing!,
              ],
            ],
          ),
          if (bottom != null) ...[
            const SizedBox(height: 16),
            bottom!,
          ],
        ],
      ),
    );
  }
}

class VendorKpiCard extends StatelessWidget {
  const VendorKpiCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.subtitle,
    this.accentColor = const Color(AppColors.electricViolet),
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final String? subtitle;
  final Color accentColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(AppColors.hairlineBorder)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.11),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 20, color: accentColor),
              ),
              const Spacer(),
              if (onTap != null)
                const Icon(Icons.chevron_left_rounded, size: 18, color: Color(AppColors.textMuted)),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontFamilyFallback: ['Cairo'],
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: Color(AppColors.textPrimary),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: Color(AppColors.textSecondary),
            ),
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: accentColor),
            ),
          ],
        ],
      ),
    );

    if (onTap == null) return card;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: card,
    );
  }
}

class VendorSectionCard extends StatelessWidget {
  const VendorSectionCard({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.trailing,
    this.padding = const EdgeInsets.all(18),
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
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
                    Text(
                      title,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: const TextStyle(fontSize: 12.5, color: Color(AppColors.textSecondary)),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class VendorStatusBadge extends StatelessWidget {
  const VendorStatusBadge({
    super.key,
    required this.status,
    this.customLabel,
  });

  final String status;
  final String? customLabel;

  static (String, Color, Color) resolve(String raw) {
    final normalized = raw.trim().toLowerCase();
    return switch (normalized) {
      'active' ||
      'approved' ||
      'verified' ||
      'delivered' ||
      'completed' ||
      'available' ||
      'paid' ||
      'accepted_by_customer' =>
        (
          switch (normalized) {
            'active' => 'نشط',
            'approved' => 'معتمد',
            'verified' => 'موثق',
            'delivered' => 'تم التسليم',
            'completed' => 'مكتمل',
            'available' => 'متاح',
            'paid' => 'مدفوع',
            _ => 'معتمد',
          },
          const Color(AppColors.success),
          const Color(AppColors.successBg),
        ),
      'pending' ||
      'draft' ||
      'pending_verification' ||
      'documents_incomplete' ||
      'submitted' ||
      'under_review' ||
      'requested' ||
      'pending_approval' ||
      'approved_pending_provider' ||
      'open' ||
      'quoted' ||
      'busy' =>
        (
          switch (normalized) {
            'draft' => 'مسودة',
            'pending_verification' => 'بانتظار التحقق',
            'documents_incomplete' => 'استكمال الوثائق',
            'submitted' => 'تم التقديم',
            'under_review' => 'قيد الفحص والمراجعة',
            'requested' => 'طلب جديد',
            'pending_approval' => 'بانتظار الموافقة',
            'approved_pending_provider' => 'معتمد بانتظار التسوية',
            'open' => 'مفتوح للتسعير',
            'quoted' => 'تم التسعير',
            'busy' => 'مشغول',
            _ => 'قيد المراجعة',
          },
          const Color(AppColors.warning),
          const Color(AppColors.warningBg),
        ),
      'accepted' ||
      'processing' ||
      'ready_for_pickup' ||
      'shipped' ||
      'in_progress' ||
      'approved_by_vendor' ||
      'item_received' =>
        (
          switch (normalized) {
            'accepted' => 'مقبول',
            'processing' => 'قيد التجهيز',
            'ready_for_pickup' => 'جاهز للمندوب',
            'shipped' => 'تم الشحن',
            'in_progress' => 'قيد التنفيذ',
            'approved_by_vendor' => 'مقبول للاسترجاع',
            'item_received' => 'تم استلام المرتجع',
            _ => 'جاري المعالجة',
          },
          const Color(AppColors.executiveNavy),
          const Color(AppColors.infoBg),
        ),
      'rejected' ||
      'cancelled' ||
      'suspended' ||
      'blocked' ||
      'expired' ||
      'resubmission_required' ||
      'additional_information_required' ||
      'rejected_by_vendor' ||
      'unavailable' ||
      'out_of_stock' =>
        (
          switch (normalized) {
            'rejected' || 'rejected_by_vendor' => 'مرفوض',
            'cancelled' => 'ملغي',
            'suspended' || 'blocked' => 'موقوف',
            'expired' => 'منتهي الصلاحية',
            'resubmission_required' => 'إعادة رفع الوثائق',
            'additional_information_required' => 'مطلوب معلومات إضافية',
            'unavailable' => 'غير متاح',
            'out_of_stock' => 'نافد',
            _ => 'يتطلب إجراء',
          },
          const Color(AppColors.error),
          const Color(AppColors.errorBg),
        ),
      _ => (raw, const Color(AppColors.textSecondary), const Color(AppColors.elevatedTint)),
    };
  }

  @override
  Widget build(BuildContext context) {
    final (label, fg, bg) = resolve(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withOpacity(0.24)),
      ),
      child: Text(
        customLabel ?? label,
        style: TextStyle(color: fg, fontSize: 11.5, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class VendorAlertBanner extends StatelessWidget {
  const VendorAlertBanner({
    super.key,
    required this.title,
    required this.message,
    this.severity = 'warning',
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final String severity;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final (fg, bg, icon) = switch (severity) {
      'error' || 'danger' => (
          const Color(AppColors.error),
          const Color(AppColors.errorBg),
          Icons.gpp_maybe_rounded,
        ),
      'success' => (
          const Color(AppColors.success),
          const Color(AppColors.successBg),
          Icons.verified_rounded,
        ),
      'info' => (
          const Color(AppColors.executiveNavy),
          const Color(AppColors.infoBg),
          Icons.info_outline_rounded,
        ),
      _ => (
          const Color(AppColors.warning),
          const Color(AppColors.warningBg),
          Icons.warning_amber_rounded,
        ),
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: fg.withOpacity(0.32)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 13.5)),
                const SizedBox(height: 2),
                Text(message, style: const TextStyle(color: Color(AppColors.textPrimary), fontSize: 12.5)),
              ],
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(width: 8),
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}
