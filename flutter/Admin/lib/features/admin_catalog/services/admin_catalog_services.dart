import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../models/admin_catalog_models.dart';

class AdminCategoriesService {
  AdminCategoriesService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));
  final ApiClient _apiClient;
  Future<AdminCategoriesPage> fetch({String search = '', String? status, int page = 1}) async { final query = <String, String>{'page': '$page', 'per_page': '15', if (search.trim().isNotEmpty) 'search': search.trim(), if (status != null && status.isNotEmpty) 'status': status}; final payload = await _apiClient.get('/admin/categories?${Uri(queryParameters: query).query}'); return AdminCategoriesPage.fromJson(payload); }
  Future<AdminCategoryItem> create(Map<String, dynamic> body) async { final payload = await _apiClient.post('/admin/categories', body: body); return AdminCategoryItem.fromJson(_map(payload['data'])); }
  Future<AdminCategoryItem> update(int id, Map<String, dynamic> body) async { final payload = await _apiClient.put('/admin/categories/$id', body: body); return AdminCategoryItem.fromJson(_map(payload['data'])); }
  Future<void> delete(int id) => _apiClient.delete('/admin/categories/$id');
}

class AdminProductsService {
  AdminProductsService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));
  final ApiClient _apiClient;
  Future<AdminCatalogPage> fetch({String search = '', String? status, int page = 1}) async { final query = <String, String>{'page': '$page', 'per_page': '15', if (search.trim().isNotEmpty) 'search': search.trim(), if (status != null && status.isNotEmpty) 'status': status}; final payload = await _apiClient.get('/admin/products?${Uri(queryParameters: query).query}'); return AdminCatalogPage.fromJson(payload); }
  Future<AdminCatalogItem> show(int id) async { final payload = await _apiClient.get('/admin/products/$id'); return AdminCatalogItem.fromJson(_map(payload['data'])); }
  Future<AdminCatalogItem> action(int id, String action, {String? reason}) async { final payload = await _apiClient.post('/admin/products/$id/$action', body: reason == null ? null : {'reason': reason}); return AdminCatalogItem.fromJson(_map(payload['data'])); }
}

class AdminServicesService {
  AdminServicesService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));
  final ApiClient _apiClient;
  Future<AdminCatalogPage> fetch({String search = '', String? status, int page = 1}) async { final query = <String, String>{'page': '$page', 'per_page': '15', if (search.trim().isNotEmpty) 'search': search.trim(), if (status != null && status.isNotEmpty) 'status': status}; final payload = await _apiClient.get('/admin/services?${Uri(queryParameters: query).query}'); return AdminCatalogPage.fromJson(payload); }
  Future<AdminCatalogItem> show(int id) async { final payload = await _apiClient.get('/admin/services/$id'); return AdminCatalogItem.fromJson(_map(payload['data'])); }
  Future<AdminCatalogItem> action(int id, String action, {String? reason}) async { final payload = await _apiClient.post('/admin/services/$id/$action', body: reason == null ? null : {'reason': reason}); return AdminCatalogItem.fromJson(_map(payload['data'])); }
}

Map<String, dynamic> _map(dynamic value) => value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
