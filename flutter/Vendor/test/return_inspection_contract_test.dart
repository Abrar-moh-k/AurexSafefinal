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
  testWidgets(
      'inspection requires real notes, selected location and per-line condition',
      (tester) async {
    Map<String, dynamic>? submitted;
    final mock = MockClient((request) async {
      final path = request.url.path;
      Object data = <Object>[];
      if (request.method == 'POST' && path.endsWith('/returns/7/inspect')) {
        submitted = jsonDecode(request.body) as Map<String, dynamic>;
        data = <String, Object>{'id': 7};
      } else if (path.endsWith('/vendor/returns')) {
        data = [
          {
            'id': 7,
            'return_number': 'RET-7',
            'order_number': 'ORD-7',
            'status': 'approved_by_vendor',
            'requested_refund_amount': 20,
            'items': [
              {'id': 11, 'product_name': 'صنف أ', 'quantity': 2},
              {'id': 12, 'product_name': 'صنف ب', 'quantity': 1},
            ],
          },
        ];
      } else if (path.endsWith('/vendor/inventory/locations')) {
        data = [
          {'id': 3, 'name': 'موقع مستلم', 'is_active': true},
          {'id': 4, 'name': 'موقع مغلق', 'is_active': false},
        ];
      }
      return http.Response(jsonEncode({'success': true, 'data': data}), 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    });
    final api = ApiClient(
        client: mock,
        tokenStorage: _Token(),
        baseUrl: 'https://example.test/api');
    addTearDown(mock.close);
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
              body: VendorOperationsTab(initialSubTab: 3, apiClient: api))),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تسجيل نتيجة الفحص'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تسجيل الفحص'));
    await tester.pumpAndSettle();
    expect(submitted, isNull);
    expect(find.text('اكتب نتيجة الفحص الفعلية، خمسة أحرف على الأقل.'),
        findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'فحص فعلي مسجل');
    await tester.tap(find.text('إعادة أصناف صالحة للبيع للمخزون'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تسجيل الفحص'));
    await tester.pumpAndSettle();
    expect(submitted, isNull);
    expect(find.text('اختر موقع الاستلام وحدد حالة كل صنف.'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    expect(find.text('موقع مغلق'), findsNothing);
    await tester.tap(find.text('موقع مستلم').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('صالح للبيع بعد الفحص').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('تالف / غير صالح للبيع').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('تسجيل الفحص'));
    await tester.pumpAndSettle();
    expect(submitted, {
      'inspection_notes': 'فحص فعلي مسجل',
      'restock_items': true,
      'initiate_refund': false,
      'restock_location_id': 3,
      'item_conditions': [
        {'id': 11, 'condition': 'saleable'},
        {'id': 12, 'condition': 'damaged'},
      ],
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'no-restock inspection still requires every condition, even when locations fail',
      (tester) async {
    Map<String, dynamic>? submitted;
    final mock = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/vendor/inventory/locations')) {
        return http.Response(jsonEncode({'message': 'unavailable'}), 503,
            headers: {'content-type': 'application/json; charset=utf-8'});
      }
      Object data = <Object>[];
      if (request.method == 'POST' && path.endsWith('/returns/10/inspect')) {
        submitted = jsonDecode(request.body) as Map<String, dynamic>;
        data = <String, Object>{'id': 10};
      } else if (path.endsWith('/vendor/returns')) {
        data = [
          {
            'id': 10,
            'return_number': 'RET-10',
            'order_number': 'ORD-10',
            'status': 'approved_by_vendor',
            'requested_refund_amount': 20,
            'items': [
              {'id': 21, 'product_name': 'صنف أ', 'quantity': 1},
              {'id': 22, 'product_name': 'صنف ب', 'quantity': 1},
            ],
          },
        ];
      }
      return http.Response(jsonEncode({'success': true, 'data': data}), 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    });
    final api = ApiClient(
        client: mock,
        tokenStorage: _Token(),
        baseUrl: 'https://example.test/api');
    addTearDown(mock.close);
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
              body: VendorOperationsTab(initialSubTab: 3, apiClient: api))),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تسجيل نتيجة الفحص'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'فحص فعلي مسجل');
    await tester.tap(find.text('تسجيل الفحص'));
    await tester.pumpAndSettle();
    expect(submitted, isNull);
    expect(find.text('حدد حالة كل صنف بعد فحصه.'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('تالف / غير صالح للبيع').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('صالح للبيع بعد الفحص').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('تسجيل الفحص'));
    await tester.pumpAndSettle();
    expect(submitted, {
      'inspection_notes': 'فحص فعلي مسجل',
      'restock_items': false,
      'initiate_refund': false,
      'item_conditions': [
        {'id': 21, 'condition': 'damaged'},
        {'id': 22, 'condition': 'saleable'},
      ],
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('reject requires vendor-supplied reason, not a fabricated policy',
      (tester) async {
    Map<String, dynamic>? submitted;
    final mock = MockClient((request) async {
      final path = request.url.path;
      Object data = <Object>[];
      if (request.method == 'PUT' && path.endsWith('/returns/8/decision')) {
        submitted = jsonDecode(request.body) as Map<String, dynamic>;
      } else if (path.endsWith('/vendor/returns')) {
        data = [
          {
            'id': 8,
            'return_number': 'RET-8',
            'status': 'requested',
            'items': []
          },
        ];
      }
      return http.Response(jsonEncode({'success': true, 'data': data}), 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    });
    final api = ApiClient(
        client: mock,
        tokenStorage: _Token(),
        baseUrl: 'https://example.test/api');
    addTearDown(mock.close);
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
                body: VendorOperationsTab(initialSubTab: 3, apiClient: api)))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('رفض'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تسجيل القرار'));
    await tester.pumpAndSettle();
    expect(submitted, isNull);
    await tester.enterText(find.byType(TextField).last, 'سبب يحدده التاجر');
    await tester.tap(find.text('تسجيل القرار'));
    await tester.pumpAndSettle();
    expect(submitted, {'decision': 'reject', 'notes': 'سبب يحدده التاجر'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('approval asks the vendor for an explicit bounded refund amount',
      (tester) async {
    Map<String, dynamic>? submitted;
    final mock = MockClient((request) async {
      final path = request.url.path;
      Object data = <Object>[];
      if (request.method == 'PUT' && path.endsWith('/returns/9/decision')) {
        submitted = jsonDecode(request.body) as Map<String, dynamic>;
      } else if (path.endsWith('/vendor/returns')) {
        data = [
          {
            'id': 9,
            'return_number': 'RET-9',
            'status': 'requested',
            'requested_refund_amount': 20,
            'items': []
          }
        ];
      }
      return http.Response(jsonEncode({'success': true, 'data': data}), 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    });
    final api = ApiClient(
        client: mock,
        tokenStorage: _Token(),
        baseUrl: 'https://example.test/api');
    addTearDown(mock.close);
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
                body: VendorOperationsTab(initialSubTab: 3, apiClient: api)))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('قبول للاستلام والفحص'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byType(TextField).first, 'قبول بعد مراجعة الطلب');
    await tester.tap(find.text('تسجيل القرار'));
    await tester.pumpAndSettle();
    expect(submitted, isNull);
    await tester.enterText(find.byType(TextField).last, '21');
    await tester.tap(find.text('تسجيل القرار'));
    await tester.pumpAndSettle();
    expect(submitted, isNull);
    await tester.enterText(find.byType(TextField).last, '15.50');
    await tester.tap(find.text('تسجيل القرار'));
    await tester.pumpAndSettle();
    expect(submitted, {
      'decision': 'approve',
      'notes': 'قبول بعد مراجعة الطلب',
      'approved_refund_amount': 15.5
    });
    expect(tester.takeException(), isNull);
  });
}
