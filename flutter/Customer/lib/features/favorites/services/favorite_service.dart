import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../models/favorite_model.dart';

class FavoriteService {
  FavoriteService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();
  final ApiClient _apiClient;

  Future<List<FavoriteModel>> fetchAll({String? type}) async {
    final suffix = type == null ? '' : '?type=$type';
    final payload = await _apiClient.get('${AppConstants.customerFavoritesPath}$suffix');
    final data = payload['data'];
    if (data is! List) throw const ApiException(message: 'Invalid favorites response.');
    return data.whereType<Map>().map((item) => FavoriteModel.fromJson(Map<String, dynamic>.from(item))).toList();
  }

  Future<bool> toggle({required String type, required int id}) async {
    final payload = await _apiClient.post(AppConstants.customerFavoriteTogglePath, body: {'type': type, 'id': id});
    final data = payload['data'];
    return payload['is_favorite'] == true || (data is Map && data['is_favorite'] == true);
  }

  Future<bool> status({required String type, required int id}) async {
    final payload = await _apiClient.get('${AppConstants.customerFavoriteStatusPath}?type=$type&id=$id');
    final data = payload['data'];
    return payload['is_favorite'] == true || (data is Map && data['is_favorite'] == true);
  }

  Future<void> remove({required String type, required int id}) async {
    await _apiClient.delete('${AppConstants.customerFavoritesPath}/$type/$id');
  }
}
