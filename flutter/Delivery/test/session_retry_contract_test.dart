import 'package:aurexsafe_delivery/app/delivery_app.dart';
import 'package:aurexsafe_delivery/core/network/api_client.dart';
import 'package:aurexsafe_delivery/models/delivery_model.dart';
import 'package:aurexsafe_delivery/services/delivery_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _CheckService extends DeliveryService {
  int checks = 0;
  int logouts = 0;
  Object failure = const ApiException('offline');

  @override
  Future<bool> hasSession() async => true;

  @override
  Future<DeliveryDriverProfile> me() async {
    checks++;
    throw failure;
  }

  @override
  Future<void> logout() async {
    logouts++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'transient cold-start failure preserves session and permits retry',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final service = _CheckService();
    await tester.pumpWidget(AurexDeliveryApp(service: service));
    await tester.pumpAndSettle();
    expect(service.checks, 1);
    expect(service.logouts, 0);
    expect(find.textContaining('لم تُحذف الجلسة'), findsOneWidget);
    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pumpAndSettle();
    expect(service.checks, 2);
    expect(service.logouts, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('unauthorized response does not clear a possibly newer session',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final service = _CheckService()
      ..failure = const ApiException('unauthorized', statusCode: 401);
    await tester.pumpWidget(AurexDeliveryApp(service: service));
    await tester.pumpAndSettle();
    expect(service.logouts, 0);
    expect(find.textContaining('تعذر التحقق من صلاحية الجلسة'), findsOneWidget);
    await tester.tap(find.text('تسجيل الخروج'));
    await tester.pumpAndSettle();
    expect(service.logouts, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
