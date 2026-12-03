import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aurexsafe_customer/features/complaints/controllers/complaint_controller.dart';
import 'package:aurexsafe_customer/features/complaints/models/complaint_model.dart';
import 'package:aurexsafe_customer/features/complaints/screens/complaint_screen.dart';
import 'package:aurexsafe_customer/features/complaints/services/complaint_service.dart';

class _FakeService extends ComplaintService {
  @override
  Future<List<ComplaintModel>> fetchMine({int page = 1}) async => const [];

  @override
  Future<ComplaintModel> create({
    required String type,
    required String title,
    required String description,
    required bool consent,
    String? preferredContact,
    int? orderId,
    int? serviceRequestId,
    int? vendorId,
    String? attachmentUrl,
    String? attachmentName,
  }) async =>
      ComplaintModel(
        id: 5,
        ticketNumber: 'CMP-UI-5',
        complaintType: type,
        title: title,
        description: description,
        attachmentUrl: null,
        attachmentName: null,
        status: 'pending',
        statusLabel: 'قيد الانتظار',
        orderId: null,
        serviceRequestId: null,
        orderNumber: null,
        serviceRequestNumber: null,
        resolution: null,
        createdAt: DateTime.utc(2026, 11, 22),
      );
}

Widget _wrap(Widget child) => MaterialApp(home: child);

void main() {
  testWidgets('complaint screen renders on a compact screen without overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = ComplaintController(service: _FakeService());
    await tester.pumpWidget(_wrap(ComplaintScreen(controller: controller)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('الشكاوى والدعم'), findsOneWidget);
    expect(find.text('نوع الشكوى'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('submitting an empty form shows validation feedback, not silence', (tester) async {
    final controller = ComplaintController(service: _FakeService());
    await tester.pumpWidget(_wrap(ComplaintScreen(controller: controller)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final submit = find.text('إرسال الشكوى');
    await tester.scrollUntilVisible(submit, 250, scrollable: find.byType(Scrollable).first);
    await tester.tap(submit);
    await tester.pump();

    expect(controller.fieldErrors['title'], isNotNull);
    expect(controller.fieldErrors['consent'], isNotNull);
    expect(find.textContaining('راجع الحقول'), findsOneWidget);
  });

  testWidgets('a valid submission shows the real ticket number', (tester) async {
    final controller = ComplaintController(service: _FakeService());
    await tester.pumpWidget(_wrap(ComplaintScreen(controller: controller)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.enterText(find.byType(TextField).first, 'المنتج تالف');
    await tester.enterText(find.byType(TextField).last, 'وصل المنتج تالفًا وأحتاج إلى استبداله فورًا.');

    final consent = find.byType(CheckboxListTile);
    await tester.ensureVisible(consent);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox));
    await tester.pump();

    final submit = find.text('إرسال الشكوى');
    await tester.scrollUntilVisible(submit, 250, scrollable: find.byType(Scrollable).first);
    await tester.tap(submit);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(controller.submittedComplaint, isNotNull);
    expect(find.textContaining('CMP-UI-5'), findsWidgets);
  });
}
