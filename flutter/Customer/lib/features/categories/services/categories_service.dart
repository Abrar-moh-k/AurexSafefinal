import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../models/category_model.dart';

class CategoriesService {
  CategoriesService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<List<CategoryModel>> fetchCategories({String query = ''}) async {
    final path = query.trim().isEmpty
        ? AppConstants.customerCategoriesPath
        : '${AppConstants.customerCategoriesPath}?q=${Uri.encodeQueryComponent(query.trim())}';
    final payload = await _apiClient.get(path);
    final data = payload['data'];
    if (data is! List) {
      throw const ApiException(message: 'Invalid categories response.');
    }
    return data
        .whereType<Map>()
        .map((item) => CategoryModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  /// Fetches a single section/category detail: children, featured products,
 /// featured services and specialised vendors.
  Future<Map<String, dynamic>> fetchSection(int id) async {
    final payload = await _apiClient.get('${AppConstants.customerCategoriesPath}/$id');
    final data = payload['data'];
    if (data is! Map) {
      throw const ApiException(message: 'Invalid section response.');
    }
    return Map<String, dynamic>.from(data);
  }
}
