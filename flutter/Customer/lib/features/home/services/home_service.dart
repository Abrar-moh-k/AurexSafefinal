import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../models/home_data.dart';

class HomeService {
  HomeService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<HomeData> fetchHome() async {
    final payload = await _apiClient.get(AppConstants.customerHomePath);
    final data = payload['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException(message: 'Invalid home response.');
    }
    return HomeData.fromJson(data);
  }
}
