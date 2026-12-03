import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/vendor_catalog_models.dart';
import '../services/vendor_catalog_service.dart';

class VendorCatalogController extends ChangeNotifier {
  VendorCatalogController({VendorCatalogService? service}) : _service = service ?? VendorCatalogService();

  final VendorCatalogService _service;

  bool isLoading = false;
  bool isSaving = false;
  String? errorMessage;

  VendorDashboardSummary? dashboard;
  List<VendorCategoryOption> categories = <VendorCategoryOption>[];
  List<VendorProductItem> products = <VendorProductItem>[];
  List<VendorServiceItem> services = <VendorServiceItem>[];
  List<VendorInventoryLocation> locations = <VendorInventoryLocation>[];
  List<VendorInventoryMovement> movements = <VendorInventoryMovement>[];
  Map<String, dynamic> inventorySummary = <String, dynamic>{};

  String productSearch = '';
  String? productStatusFilter;
  String serviceSearch = '';
  String? serviceStatusFilter;
  String? stockStateFilter;

  Future<void> loadInitial() async {
    if (isLoading) return;
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _service.fetchDashboard(),
        _service.fetchCategories(),
        _service.fetchProducts(status: productStatusFilter, search: productSearch),
        _service.fetchServices(status: serviceStatusFilter, search: serviceSearch),
      ]);
      dashboard = results[0] as VendorDashboardSummary;
      categories = results[1] as List<VendorCategoryOption>;
      products = results[2] as List<VendorProductItem>;
      services = results[3] as List<VendorServiceItem>;
    } on ApiException catch (e) {
      errorMessage = e.detailedMessage;
    } catch (_) {
      errorMessage = 'تعذر تحميل بيانات لوحة التاجر.';
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshProducts({String? status, String? search}) async {
    productStatusFilter = status;
    if (search != null) productSearch = search;
    try {
      products = await _service.fetchProducts(status: productStatusFilter, search: productSearch);
      notifyListeners();
    } on ApiException catch (e) {
      errorMessage = e.detailedMessage;
      notifyListeners();
    }
  }

  Future<void> refreshServices({String? status, String? search}) async {
    serviceStatusFilter = status;
    if (search != null) serviceSearch = search;
    try {
      services = await _service.fetchServices(status: serviceStatusFilter, search: serviceSearch);
      notifyListeners();
    } on ApiException catch (e) {
      errorMessage = e.detailedMessage;
      notifyListeners();
    }
  }

  Future<void> loadInventory({String? stockState}) async {
    stockStateFilter = stockState;
    try {
      final results = await Future.wait([
        _service.fetchInventory(stockState: stockStateFilter),
        _service.fetchLocations(),
        _service.fetchMovements(),
      ]);
      final invMap = results[0] as Map<String, dynamic>;
      final rawSummary = invMap['stats'] ?? invMap['summary'];
      inventorySummary = rawSummary is Map
          ? Map<String, dynamic>.from(rawSummary)
          : <String, dynamic>{};
      if (invMap['data'] is List) {
        products = (invMap['data'] as List)
            .whereType<Map>()
            .map((e) => VendorProductItem.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      locations = results[1] as List<VendorInventoryLocation>;
      movements = results[2] as List<VendorInventoryMovement>;
      notifyListeners();
    } on ApiException catch (e) {
      errorMessage = e.detailedMessage;
      notifyListeners();
    }
  }

  Future<String?> saveProduct({int? id, required Map<String, dynamic> body}) async {
    isSaving = true;
    notifyListeners();
    try {
      await _service.saveProduct(id: id, body: body);
      await loadInitial();
      return null;
    } on ApiException catch (e) {
      return e.detailedMessage;
    } catch (_) {
      return 'تعذر حفظ المنتج.';
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<String?> duplicateProduct(int id) async {
    try {
      await _service.duplicateProduct(id);
      await refreshProducts(status: productStatusFilter, search: productSearch);
      return null;
    } on ApiException catch (e) {
      return e.detailedMessage;
    }
  }

  Future<String?> toggleProductVisibility(int id, bool visible) async {
    try {
      await _service.toggleProductVisibility(id, visible);
      await refreshProducts(status: productStatusFilter, search: productSearch);
      return null;
    } on ApiException catch (e) {
      return e.detailedMessage;
    }
  }

  Future<String?> deleteProduct(int id) async {
    try {
      await _service.deleteProduct(id);
      await refreshProducts(status: productStatusFilter, search: productSearch);
      return null;
    } on ApiException catch (e) {
      return e.detailedMessage;
    }
  }

  Future<String?> saveService({int? id, required Map<String, dynamic> body}) async {
    isSaving = true;
    notifyListeners();
    try {
      await _service.saveService(id: id, body: body);
      await loadInitial();
      return null;
    } on ApiException catch (e) {
      return e.detailedMessage;
    } catch (_) {
      return 'تعذر حفظ الخدمة.';
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<String?> updateServiceAvailability(int id, String status) async {
    try {
      await _service.updateServiceAvailability(id, status);
      await refreshServices(status: serviceStatusFilter, search: serviceSearch);
      return null;
    } on ApiException catch (e) {
      return e.detailedMessage;
    }
  }

  Future<String?> deleteService(int id) async {
    try {
      await _service.deleteService(id);
      await refreshServices(status: serviceStatusFilter, search: serviceSearch);
      return null;
    } on ApiException catch (e) {
      return e.detailedMessage;
    }
  }

  Future<String?> createWarehouse(Map<String, dynamic> body) async {
    try {
      await _service.createLocation(body);
      await loadInventory(stockState: stockStateFilter);
      return null;
    } on ApiException catch (e) {
      return e.detailedMessage;
    }
  }

  Future<String?> adjustStock(Map<String, dynamic> body) async {
    try {
      await _service.adjustInventory(body);
      await loadInventory(stockState: stockStateFilter);
      return null;
    } on ApiException catch (e) {
      return e.detailedMessage;
    }
  }

  Future<String> uploadFile({String? filePath, Uint8List? bytes, String? fileName}) {
    return _service.uploadAsset(filePath: filePath, bytes: bytes, fileName: fileName);
  }

  Future<String> exportCsv() => _service.exportInventoryCsv();

  Future<Map<String, dynamic>> importCsv({String? filePath, Uint8List? bytes, String? fileName}) async {
    final res = await _service.importInventoryCsv(filePath: filePath, bytes: bytes, fileName: fileName);
    await loadInventory(stockState: stockStateFilter);
    return res;
  }
}
