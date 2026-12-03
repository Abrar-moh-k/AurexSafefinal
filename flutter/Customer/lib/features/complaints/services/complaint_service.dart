import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../models/complaint_model.dart';

class ComplaintService {
  ComplaintService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();
  final ApiClient _apiClient;

  Future<ComplaintModel> create({
    required String type,
    required String title,
    required String description,
    required bool consent,
    String? preferredContact,
    int? orderId,
    int? serviceRequestId,
    int? vendorId,
    String? attachmentUrl,
    String? attachmentName,
  }) async {
    final payload = await _apiClient.post(AppConstants.customerComplaintsPath, body: {
      'complaint_type': type,
      'title': title.trim(),
      'description': description.trim(),
      'consent': consent,
      'preferred_contact': preferredContact ?? 'app',
      if (orderId != null) 'order_id': orderId,
      if (serviceRequestId != null) 'service_request_id': serviceRequestId,
      if (vendorId != null) 'vendor_id': vendorId,
      if (attachmentUrl != null) 'attachment_url': attachmentUrl,
      if (attachmentName != null) 'attachment_name': attachmentName,
    });
    return _parse(payload);
  }

  /// Latest complaints for the signed-in customer (server-paginated).
  Future<List<ComplaintModel>> fetchMine({int page = 1}) async {
    final payload = await _apiClient.get('${AppConstants.customerComplaintsPath}?page=$page');
    final data = payload['data'];
    if (data is! List) throw const ApiException(message: 'Invalid complaints response.');
    return data.whereType<Map>().map((item) => ComplaintModel.fromJson(Map<String, dynamic>.from(item))).toList();
  }

  /// Full complaint including its timeline and resolution.
  Future<ComplaintModel> fetch(int id) async => _parse(await _apiClient.get('${AppConstants.customerComplaintsPath}/$id'));

  Future<Map<String, dynamic>> upload(String filePath) async {
    final payload = await _apiClient.postMultipart(AppConstants.customerUploadsPath, filePath: filePath);
    final data = payload['data'];
    if (data is! Map) throw const ApiException(message: 'Invalid upload response.');
    return Map<String, dynamic>.from(data);
  }

  ComplaintModel _parse(Map<String, dynamic> payload) {
    final data = payload['data'];
    if (data is! Map) throw const ApiException(message: 'Invalid complaint response.');
    return ComplaintModel.fromJson(Map<String, dynamic>.from(data));
  }
}
