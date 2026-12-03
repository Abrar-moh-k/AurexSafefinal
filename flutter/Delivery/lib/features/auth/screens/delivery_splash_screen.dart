import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';

class DeliverySplashScreen extends StatelessWidget {
  const DeliverySplashScreen(
      {super.key,
      this.subtitle = 'جارٍ التحقق من الجلسة وتجهيز لوحة المندوب...'});

  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.matteCharcoal,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: AppColors.softLilac,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.softLilac.withOpacity(0.28),
                        blurRadius: 28,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.local_shipping_rounded,
                    size: 46,
                    color: AppColors.matteCharcoal,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                const Text(
                  'AurexSafe Delivery',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.pureWhite,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.mintGreen.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(AppSpacing.pillRadius),
                    border: Border.all(
                        color: AppColors.mintGreen.withOpacity(0.35)),
                  ),
                  child: const Text(
                    'منصة مندوبي التوصيل المعتمدين',
                    style: TextStyle(
                      color: AppColors.mintGreen,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),
                const SizedBox(
                  width: 30,
                  height: 30,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.8,
                    color: AppColors.softLilac,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.pureWhite.withOpacity(0.72),
                    fontSize: 13,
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
