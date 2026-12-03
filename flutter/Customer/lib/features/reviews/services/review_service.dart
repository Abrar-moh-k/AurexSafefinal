import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../models/review_model.dart';

class ReviewService {
  ReviewService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();
  final ApiClient _apiClient;
  Future<List<ReviewModel>> fetchFor({required String type, required int id}) async { final path = type == 'product' ? '${AppConstants.productReviewsPath}/$id/reviews' : '${AppConstants.serviceReviewsPath}/$id/reviews'; return _parse(await _apiClient.get(path)); }
  Future<List<ReviewModel>> fetchMine() async => _parse(await _apiClient.get('${AppConstants.customerReviewsPath}/mine'));
  Future<Map<String, dynamic>> eligibility({required String type, required int id, int? orderId, int? serviceRequestId}) async { final query = <String, String>{'type': type, 'item_id': '$id', if (orderId != null) 'order_id': '$orderId', if (serviceRequestId != null) 'service_request_id': '$serviceRequestId'}; final uri = Uri(queryParameters: query).query; final payload = await _apiClient.get('${AppConstants.customerReviewEligibilityPath}?$uri'); final data = payload['data']; return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{}; }
  Future<ReviewModel> create({required String type, required int itemId, required int rating, String? title, String? body, int? orderId, int? serviceRequestId}) async { final payload = await _apiClient.post(AppConstants.customerReviewsPath, body: {'type': type, 'item_id': itemId, 'rating': rating, if (title != null) 'title': title, if (body != null) 'body': body, if (orderId != null) 'order_id': orderId, if (serviceRequestId != null) 'service_request_id': serviceRequestId}); final data = payload['data']; if (data is! Map) throw const ApiException(message: 'Invalid review response.'); return ReviewModel.fromJson(Map<String, dynamic>.from(data)); }
  List<ReviewModel> _parse(Map<String, dynamic> payload) { final data = payload['data']; if (data is! List) throw const ApiException(message: 'Invalid reviews response.'); return data.whereType<Map>().map((e) => ReviewModel.fromJson(Map<String, dynamic>.from(e))).toList(); }
}
