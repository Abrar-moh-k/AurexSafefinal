import 'package:aurexsafe_delivery/core/theme/app_theme.dart';
import 'package:aurexsafe_delivery/core/widgets/delivery_status_badge.dart';
import 'package:aurexsafe_delivery/features/auth/screens/delivery_login_screen.dart';
import 'package:aurexsafe_delivery/features/auth/screens/delivery_pending_screen.dart';
import 'package:aurexsafe_delivery/features/auth/screens/delivery_splash_screen.dart';
import 'package:aurexsafe_delivery/models/delivery_ops_models.dart';
import 'package:aurexsafe_delivery/services/delivery_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrapRtl(Widget child, {ThemeMode mode = ThemeMode.light}) {
  return MaterialApp(
    theme: AurexDeliveryTheme.light(),
    darkTheme: AurexDeliveryTheme.dark(),
    themeMode: mode,
    home: Directionality(textDirection: TextDirection.rtl, child: child),
  );
}

void main() {
  testWidgets('DeliverySplashScreen renders brand identity cleanly',
      (tester) async {
    await tester.pumpWidget(_wrapRtl(const DeliverySplashScreen()));
    expect(find.text('AurexSafe Delivery'), findsOneWidget);
    expect(find.text('منصة مندوبي التوصيل المعتمدين'), findsOneWidget);
  });

  testWidgets(
      'DeliveryLoginScreen validates identifier & password on 320px compact screen without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrapRtl(
        DeliveryLoginScreen(
          service: DeliveryService(),
          onSignedIn: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('تسجيل دخول المندوب'), findsOneWidget);
    expect(find.text('البريد الإلكتروني أو رقم الهاتف'), findsOneWidget);
    expect(find.text('كلمة المرور'), findsOneWidget);

    await tester.ensureVisible(find.text('تسجيل الدخول'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تسجيل الدخول'));
    await tester.pumpAndSettle();

    expect(find.text('أدخل البريد الإلكتروني أو رقم الهاتف'), findsOneWidget);
    expect(find.text('أدخل كلمة المرور'), findsOneWidget);
  });

  testWidgets(
      'DeliveryAccountGateScreen renders documents_required state with application number & missing docs',
      (tester) async {
    const status = DeliveryAccountApprovalStatus(
      status: 'documents_required',
      applicationNumber: 'DRV-20261122-AB12',
      reason: 'يرجى رفع صورة واضحة لرخصة القيادة',
      missingDocuments: ['driver_license', 'vehicle_registration'],
    );

    await tester.pumpWidget(
      _wrapRtl(
        DeliveryAccountGateScreen(
          status: 'documents_required',
          approvalStatus: status,
          onRefresh: () {},
          onLogout: () {},
        ),
        mode: ThemeMode.dark,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('يلزم استكمال الوثائق المطلوبة'), findsOneWidget);
    expect(find.text('DRV-20261122-AB12'), findsOneWidget);
    expect(find.text('رخصة القيادة السارية'), findsOneWidget);
  });

  testWidgets(
      'DeliveryStatusBadge displays correct Arabic labels for all statuses',
      (tester) async {
    await tester.pumpWidget(
      _wrapRtl(
        const Scaffold(
          body: Wrap(
            children: [
              DeliveryStatusBadge(status: 'assigned'),
              DeliveryStatusBadge(status: 'out_for_delivery'),
              DeliveryStatusBadge(status: 'arrived'),
              DeliveryStatusBadge(status: 'delivered'),
              DeliveryStatusBadge(status: 'failed'),
            ],
          ),
        ),
      ),
    );
    expect(find.text('مسندة جديدة'), findsOneWidget);
    expect(find.text('في طريق التسليم'), findsOneWidget);
    expect(find.text('وصل للموقع'), findsOneWidget);
    expect(find.text('تم التسليم'), findsOneWidget);
    expect(find.text('تعذر التسليم'), findsOneWidget);
  });
}
