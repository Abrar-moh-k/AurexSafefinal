import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:aurexsafe_admin/core/network/api_client.dart';
import 'package:aurexsafe_admin/core/storage/token_storage.dart';
import 'package:aurexsafe_admin/features/admin_delivery/models/admin_delivery_ops_models.dart';
import 'package:aurexsafe_admin/features/admin_delivery/screens/admin_delivery_ops_screens.dart';
import 'package:aurexsafe_admin/features/admin_delivery/services/admin_delivery_ops_service.dart';

class FakeDocuments extends AdminDeliveryOpsService {
  int? requested;
  final bytes = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/aY0AAAAASUVORK5CYII=');

  @override
  Future<OpsPage<AdminDocumentModel>> documents({String reviewStatus = '', int? driverId, int page = 1}) async => const OpsPage(items: [
        AdminDocumentModel(id: 42, documentType: 'national_id', reviewStatus: 'pending', documentTypeLabel: 'هوية', fileUrl: 'https://malicious.invalid/ignore-me'),
      ]);

  @override
  Future<Uint8List> documentBytes(int id) async {
    requested = id;
    return bytes;
  }
}

void main() {
  test('document fetch uses configured API path and bearer token, not a response URL', () async {
    final tokens = TokenStorage(key: 'test-document-token');
    await tokens.saveToken('synthetic-token');
    final client = ApiClient(
      baseUrl: 'https://api.example.test/api',
      tokenStorage: tokens,
      client: MockClient((request) async {
        expect(request.url.toString(), 'https://api.example.test/api/admin/delivery/documents/42/download');
        expect(request.headers['Authorization'], 'Bearer synthetic-token');
        return http.Response.bytes([1, 2, 3], 200);
      }),
    );
    final bytes = await AdminDeliveryOpsService(apiClient: client).documentBytes(42);
    expect(bytes, [1, 2, 3]);
    client.dispose();
    await tokens.clearToken();
  });

  testWidgets('admin opens authenticated document preview instead of displaying file URL', (tester) async {
    final service = FakeDocuments();
    await tester.pumpWidget(MaterialApp(home: DeliveryOpsScreen(service: service, initialTab: 1)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('عرض الملف'));
    await tester.pumpAndSettle();
    expect(service.requested, 42);
    expect(find.byType(Image), findsWidgets);
    expect(find.textContaining('malicious.invalid'), findsNothing);
    expect(find.text('حفظ نسخة'), findsOneWidget);
  });
}
