import 'dart:typed_data';

import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../models/vendor_catalog_models.dart';

class VendorCatalogService {
  VendorCatalogService({ApiClient? apiClient}) : _api = apiClient ?? ApiClient();

  final ApiClient _api;

  Future<VendorDashboardSummary> fetchDashboard() async {
    final res = await _api.get(AppConstants.vendorDashboardPath);
    return VendorDashboardSummary.fromJson(_map(res['data']));
  }

  Future<List<VendorCategoryOption>> fetchCategories() async {
    final res = await _api.get(AppConstants.customerCategoriesPath);
    final raw = res['data'] is List ? res['data'] as List : (_map(res['data'])['items'] as List? ?? const <dynamic>[]);
    return raw.whereType<Map>().map((e) => VendorCategoryOption.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<List<VendorProductItem>> fetchProducts({String? status, String? search}) async {
    final q = <String, String>{
      'per_page': '50',
      if (status != null && status.isNotEmpty) 'status': status,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
    };
    final res = await _api.get('${AppConstants.vendorProductsPath}?${Uri(queryParameters: q).query}');
    return _list(res['data'], VendorProductItem.fromJson);
  }

  Future<VendorProductItem> saveProduct({int? id, required Map<String, dynamic> body}) async {
    final res = id == null
        ? await _api.post(AppConstants.vendorProductsPath, body: body)
        : await _api.put('${AppConstants.vendorProductsPath}/$id', body: body);
    return VendorProductItem.fromJson(_map(res['data']));
  }

  Future<VendorProductItem> duplicateProduct(int id) async {
    final res = await _api.post('${AppConstants.vendorProductsPath}/$id/duplicate');
    return VendorProductItem.fromJson(_map(res['data']));
  }

  Future<void> toggleProductVisibility(int id, bool visible) async {
    // Laravel validates `status` (approved|hidden), not the boolean `visible`
    // (App\Http\Controllers\Api\Vendor\ProductController::visibility).
    await _api.put(
      '${AppConstants.vendorProductsPath}/$id/visibility',
      body: {'status': visible ? 'approved' : 'hidden'},
    );
  }

  Future<void> deleteProduct(int id) async {
    await _api.delete('${AppConstants.vendorProductsPath}/$id');
  }

  Future<List<VendorServiceItem>> fetchServices({String? status, String? search}) async {
    final q = <String, String>{
      'per_page': '50',
      if (status != null && status.isNotEmpty) 'status': status,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
    };
    final res = await _api.get('${AppConstants.vendorServicesPath}?${Uri(queryParameters: q).query}');
    return _list(res['data'], VendorServiceItem.fromJson);
  }

  Future<VendorServiceItem> saveService({int? id, required Map<String, dynamic> body}) async {
    final res = id == null
        ? await _api.post(AppConstants.vendorServicesPath, body: body)
        : await _api.put('${AppConstants.vendorServicesPath}/$id', body: body);
    return VendorServiceItem.fromJson(_map(res['data']));
  }

  Future<void> updateServiceAvailability(int id, String availabilityStatus) async {
    await _api.put(
      '${AppConstants.vendorServicesPath}/$id/availability',
      body: {'availability_status': availabilityStatus},
    );
  }

  Future<void> deleteService(int id) async {
    await _api.delete('${AppConstants.vendorServicesPath}/$id');
  }

  Future<String> uploadAsset({String? filePath, Uint8List? bytes, String? fileName}) async {
    final res = await _api.postMultipart(
      AppConstants.vendorUploadsPath,
      filePath: filePath,
      bytes: bytes,
      fileName: fileName,
    );
    return _map(res['data'])['url']?.toString() ?? '';
  }

  // Multi-Location Inventory & Stock Ledger
  Future<Map<String, dynamic>> fetchInventory({String? stockState, String? search}) async {
    final q = <String, String>{
      'per_page': '50',
      if (stockState != null && stockState.isNotEmpty) 'stock_filter': stockState,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
    };
    return _api.get('${AppConstants.vendorInventoryPath}?${Uri(queryParameters: q).query}');
  }

  Future<List<VendorInventoryLocation>> fetchLocations() async {
    final res = await _api.get(AppConstants.vendorInventoryLocationsPath);
    return _list(res['data'], VendorInventoryLocation.fromJson);
  }

  Future<VendorInventoryLocation> createLocation(Map<String, dynamic> body) async {
    final res = await _api.post(AppConstants.vendorInventoryLocationsPath, body: body);
    return VendorInventoryLocation.fromJson(_map(res['data']));
  }

  Future<void> adjustInventory(Map<String, dynamic> body) async {
    await _api.post(AppConstants.vendorInventoryAdjustmentsPath, body: body);
  }

  Future<List<VendorInventoryMovement>> fetchMovements() async {
    final res = await _api.get(AppConstants.vendorInventoryMovementsPath);
    return _list(res['data'], VendorInventoryMovement.fromJson);
  }

  Future<String> exportInventoryCsv() async {
    return _api.getRawText(AppConstants.vendorInventoryExportPath);
  }

  Future<Map<String, dynamic>> importInventoryCsv({String? filePath, Uint8List? bytes, String? fileName}) async {
    return _api.postMultipart(
      AppConstants.vendorInventoryImportPath,
      filePath: filePath,
      bytes: bytes,
      fileName: fileName,
    );
  }

  static Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
  static List<T> _list<T>(dynamic v, T Function(Map<String, dynamic>) parser) =>
      v is List ? v.whereType<Map>().map((e) => parser(Map<String, dynamic>.from(e))).toList() : <T>[];
}
