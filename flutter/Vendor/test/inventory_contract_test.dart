import 'dart:convert';

import 'package:aurexsafe_vendor/core/network/api_client.dart';
import 'package:aurexsafe_vendor/core/storage/token_storage.dart';
import 'package:aurexsafe_vendor/features/vendor_catalog/controllers/vendor_catalog_controller.dart';
import 'package:aurexsafe_vendor/features/vendor_catalog/models/vendor_catalog_models.dart';
import 'package:aurexsafe_vendor/features/vendor_catalog/services/vendor_catalog_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _SyntheticTokenStorage extends TokenStorage {
  @override
  Future<String?> readToken() async => 'test-token';
}

void main() {
  test('inventory models accept current and historical API fields', () {
    expect(VendorInventoryLocation.fromJson({'id': 1, 'is_default': true}).isPrimary, isTrue);
    expect(VendorInventoryLocation.fromJson({'id': 1, 'is_primary': true}).isPrimary, isTrue);
    expect(VendorInventoryMovement.fromJson({'quantity_change': -3}).quantityDelta, -3);
    expect(VendorInventoryMovement.fromJson({'quantity_delta': 7}).quantityDelta, 7);
  });

  test('inventory controller reads stats and sends the server filter name', () async {
    String? filter;
    final client = MockClient((request) async {
      expect(request.headers['Authorization'], 'Bearer test-token');
      final path = request.url.path;
      if (path.endsWith('/inventory/locations')) {
        return http.Response(jsonEncode({'data': [{'id': 1, 'is_default': true}]}), 200);
      }
      if (path.endsWith('/inventory/movements')) {
        return http.Response(jsonEncode({'data': [{'id': 1, 'quantity_change': -3}]}), 200);
      }
      if (path.endsWith('/inventory')) {
        filter = request.url.queryParameters['stock_filter'];
        return http.Response(jsonEncode({'data': <dynamic>[], 'stats': {'total_skus': 8, 'low_stock_count': 2}}), 200);
      }
      return http.Response('{}', 404);
    });
    final service = VendorCatalogService(apiClient: ApiClient(
      client: client,
      tokenStorage: _SyntheticTokenStorage(),
      baseUrl: 'https://example.test/api',
    ));
    final controller = VendorCatalogController(service: service);
    await controller.loadInventory(stockState: 'low_stock');
    expect(filter, 'low_stock');
    expect(controller.inventorySummary['total_skus'], 8);
    expect(controller.inventorySummary['low_stock_count'], 2);
    expect(controller.locations.single.isPrimary, isTrue);
    expect(controller.movements.single.quantityDelta, -3);
    expect(controller.errorMessage, isNull);
    controller.dispose();
    client.close();
  });
}
