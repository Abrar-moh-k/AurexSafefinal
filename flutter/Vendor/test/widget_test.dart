import 'package:aurexsafe_vendor/core/theme/app_theme.dart';
import 'package:aurexsafe_vendor/core/widgets/vendor_ui_kit.dart';
import 'package:aurexsafe_vendor/features/vendor_auth/controllers/vendor_auth_controller.dart';
import 'package:aurexsafe_vendor/features/vendor_auth/models/vendor_auth_models.dart';
import 'package:aurexsafe_vendor/features/vendor_auth/screens/vendor_auth_screens.dart';
import 'package:aurexsafe_vendor/features/vendor_catalog/models/vendor_catalog_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Vendor KYB & Catalog Models', () {
    test('VendorAccount parses progressive onboarding status and completion percentage', () {
      final account = VendorAccount.fromJson({
        'id': 42,
        'store_name': 'شركة الدرع الآمن',
        'store_description': 'حلول إطفاء الحريق',
        'business_type': 'company',
        'status': 'pending',
        'onboarding_status': 'submitted',
        'completion_percentage': 100,
        'offers_products': true,
        'offers_services': true,
      });

      expect(account.id, 42);
      expect(account.isPending, isTrue);
      expect(account.onboardingStatus, 'submitted');
      expect(account.completionPercentage, 100);
      expect(account.statusLabel, contains('تم إرسال ملف التوثيق'));
    });

    test('VendorProductItem computes available quantity and low-stock state accurately', () {
      final item = VendorProductItem.fromJson({
        'id': 9,
        'name': 'طفاية بودرة جافة 6 كجم',
        'sku': 'FE-6KG',
        'price': 145,
        'stock_quantity': 7,
        'reserved_quantity': 4,
        'low_stock_threshold': 5,
        'safety_certifications': ['SASO', 'UL'],
        'status': 'approved',
      });

      expect(item.availableQuantity, 3);
      expect(item.isLowStock, isTrue);
      expect(item.safetyCertifications, containsAll(['SASO', 'UL']));
    });

    test('VendorStatusBadge resolves KYB and operational statuses cleanly', () {
      final (activeLabel, _, _) = VendorStatusBadge.resolve('active');
      final (expiredLabel, _, _) = VendorStatusBadge.resolve('expired');
      expect(activeLabel, 'نشط');
      expect(expiredLabel, 'منتهي الصلاحية');
    });
  });

  group('Vendor Responsive RTL UI', () {
    Widget wrapRtl(Widget child) {
      return MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: AppTheme.light(),
        builder: (_, c) => Directionality(textDirection: TextDirection.rtl, child: c!),
        home: child,
      );
    }

    testWidgets('VendorLoginScreen renders cleanly on 320dp narrow mobile and 1280dp desktop without overflow',
        (tester) async {
      final controller = VendorAuthController();

      tester.view.physicalSize = const Size(320, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(wrapRtl(VendorLoginScreen(controller: controller)));
      await tester.pumpAndSettle();

      expect(find.text('بوابة التاجر التنفيذية'), findsOneWidget);
      expect(find.text('تسجيل منشأة / تاجر جديد (KYB)'), findsOneWidget);
      expect(tester.takeException(), isNull);

      tester.view.physicalSize = const Size(1280, 900);
      await tester.pumpWidget(wrapRtl(VendorLoginScreen(controller: controller)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
