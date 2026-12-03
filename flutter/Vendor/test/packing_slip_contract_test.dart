import 'dart:convert';

import 'package:aurexsafe_vendor/core/network/api_client.dart';
import 'package:aurexsafe_vendor/core/storage/token_storage.dart';
import 'package:aurexsafe_vendor/features/vendor_operations/vendor_operations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Token extends TokenStorage {
  @override
  Future<String?> readToken() async => 'synthetic-token';
}

void main() {
  testWidgets('packing slip shows variant and each allocation; mixed order is read-only', (tester) async {
    final mock = MockClient((request) async {
      final path = request.url.path;
      Object data = <Object>[];
      if (path.endsWith('/vendor/orders/42/packing-slip')) {
        data = {
          'slip_number': 'PK-42',
          'order_number': 'ORD-42',
          'customer': {'name': 'Synthetic customer'},
          'vendor_subtotal': 100,
          'items': [
            {
              'product_name': 'Synthetic product',
              'sku': 'SIZE-S',
              'quantity': 8,
              'line_total': 100,
              'variant': {'id': 11, 'name': 'المقاس', 'value': 'صغير'},
              'stock_allocations': [
                {'location_id': 1, 'location_name': 'الرئيسي', 'quantity': 6, 'restored': false},
                {'location_id': 2, 'location_name': 'الثاني', 'quantity': 2, 'restored': true},
              ],
            },
            {'product_name': 'Legacy item', 'quantity': 1, 'line_total': 0, 'stock_allocations': []},
          ],
        };
      } else if (path.endsWith('/vendor/orders')) {
        data = [
          {'id': 42, 'order_number': 'ORD-42', 'status': 'pending', 'vendor_subtotal': 100, 'vendor_can_update_status': false},
        ];
      }
      return http.Response(jsonEncode({'data': data}), 200, headers: {'content-type': 'application/json; charset=utf-8'});
    });
    final api = ApiClient(client: mock, tokenStorage: _Token(), baseUrl: 'https://example.test/api');
    addTearDown(mock.close);
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      home: Directionality(textDirection: TextDirection.rtl, child: Scaffold(body: VendorOperationsTab(apiClient: api))),
    ));
    await tester.pumpAndSettle();
    expect(find.text('الطلب يضم أكثر من متجر؛ يلزم تنسيق الإدارة لتغيير حالته.'), findsOneWidget);
    expect(find.text('قبول الطلب'), findsNothing);
    await tester.tap(find.text('بوليصة التحضير والتفاصيل'));
    await tester.pumpAndSettle();
    expect(find.text('الخيار: المقاس — صغير'), findsOneWidget);
    expect(find.text('المستودع: الرئيسي • الكمية: 6'), findsOneWidget);
    expect(find.text('المستودع: الثاني • الكمية: 2 • أُعيد المخزون'), findsOneWidget);
    expect(find.text('مصدر المخزون غير مسجل؛ يلزم التحقق للطلبات القديمة.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
