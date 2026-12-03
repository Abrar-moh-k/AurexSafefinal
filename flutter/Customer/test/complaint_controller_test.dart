import 'package:flutter_test/flutter_test.dart';

import 'package:aurexsafe_customer/core/network/api_client.dart';
import 'package:aurexsafe_customer/features/complaints/controllers/complaint_controller.dart';
import 'package:aurexsafe_customer/features/complaints/models/complaint_model.dart';
import 'package:aurexsafe_customer/features/complaints/services/complaint_service.dart';

/// Fake service: the controller is the unit under test, no HTTP is involved.
class _FakeComplaintService extends ComplaintService {
  _FakeComplaintService({this.createError});

  final ApiException? createError;
  int createCalls = 0;
  int uploadCalls = 0;
  Map<String, dynamic>? lastPayload;

  ComplaintModel _model({int id = 1}) => ComplaintModel(
        id: id,
        ticketNumber: 'CMP-TEST-$id',
        complaintType: 'product',
        title: 'عنوان الشكوى',
        description: 'وصف كافٍ للمشكلة',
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
        typeLabel: 'مشكلة في منتج',
      );

  @override
  Future<List<ComplaintModel>> fetchMine({int page = 1}) async => [_model(id: 9)];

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
  }) async {
    createCalls += 1;
    lastPayload = {
      'type': type,
      'title': title,
      'description': description,
      'consent': consent,
      'preferred_contact': preferredContact,
    };
    if (createError != null) throw createError!;
    return _model();
  }
}

void main() {
  test('rejects an empty form with field-level errors (no silent no-op)', () async {
    final service = _FakeComplaintService();
    final controller = ComplaintController(service: service);

    final result = await controller.submit();

    expect(result, isNull);
    expect(service.createCalls, 0);
    expect(controller.fieldErrors['title'], isNotNull);
    expect(controller.fieldErrors['description'], isNotNull);
    expect(controller.fieldErrors['consent'], isNotNull);
    expect(controller.errorMessage, isNotNull);
    expect(controller.status, ComplaintStatus.initial);
  });

  test('rejects a too-short description and missing consent', () async {
    final controller = ComplaintController(service: _FakeComplaintService());
    controller.titleController.text = 'عنوان';
    controller.descriptionController.text = 'قصير';

    final result = await controller.submit();

    expect(result, isNull);
    expect(controller.fieldErrors['description'], contains('١٠'));
    expect(controller.fieldErrors['consent'], isNotNull);
  });

  test('submits with consent and clears the form on success', () async {
    final service = _FakeComplaintService();
    final controller = ComplaintController(service: service, orderId: 12);

    controller.titleController.text = 'المنتج تالف';
    controller.descriptionController.text = 'وصل المنتج تالفًا وأحتاج إلى استبداله.';
    controller.setType('product');
    controller.setPreferredContact('phone');
    controller.setConsent(true);

    final created = await controller.submit();

    expect(created, isNotNull);
    expect(service.createCalls, 1);
    expect(service.lastPayload?['consent'], true);
    expect(service.lastPayload?['preferred_contact'], 'phone');
    expect(controller.status, ComplaintStatus.success);
    expect(controller.titleController.text, isEmpty);
    expect(controller.descriptionController.text, isEmpty);
    expect(controller.consent, isFalse);
    expect(controller.complaints.first.ticketNumber, 'CMP-TEST-1');
    expect(controller.submittedComplaint, isNotNull);
  });

  test('keeps the form and shows the server message when submission fails', () async {
    final service = _FakeComplaintService(
      createError: const ApiException(
        message: 'يجب الموافقة على مشاركة البيانات اللازمة لمعالجة الشكوى.',
        statusCode: 422,
        errors: {
          'consent': ['يجب الموافقة على مشاركة البيانات اللازمة لمعالجة الشكوى.'],
        },
      ),
    );
    final controller = ComplaintController(service: service);

    controller.titleController.text = 'عنوان الشكوى';
    controller.descriptionController.text = 'وصف كافٍ للمشكلة يوضح الحالة.';
    controller.setConsent(true);

    final created = await controller.submit();

    expect(created, isNull);
    expect(controller.status, ComplaintStatus.initial);
    expect(controller.errorMessage, contains('الموافقة'));
    expect(controller.fieldErrors['consent'], isNotNull);
    expect(controller.titleController.text, 'عنوان الشكوى');
    expect(controller.submittedComplaint, isNull);
  });

  test('loads the customer complaints list', () async {
    final controller = ComplaintController(service: _FakeComplaintService());
    await controller.loadMine();
    expect(controller.complaints, hasLength(1));
    expect(controller.hasError, isFalse);
  });
}
