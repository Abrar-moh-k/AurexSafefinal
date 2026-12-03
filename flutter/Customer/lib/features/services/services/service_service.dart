import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../models/service_model.dart';
import '../models/service_request_model.dart';
import '../models/service_request_list_item_model.dart';

class ServiceRequestStatusSnapshot {
  const ServiceRequestStatusSnapshot({required this.id, required this.requestNumber, required this.status, required this.statusLabel, required this.receivedConfirmation, this.updatedAt});

  final int id;
  final String requestNumber;
  final String status;
  final String statusLabel;
  final bool receivedConfirmation;
  final DateTime? updatedAt;
}

class ServiceService {
  ServiceService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<ServiceModel> fetchService(int serviceId) async {
    final payload = await _apiClient.get('${AppConstants.customerServicePath}/$serviceId');
    final data = payload['data'];
    if (data is! Map) throw const ApiException(message: 'Invalid service response.');
    final json = Map<String, dynamic>.from(data);
    final rawRelated = json['related_services'];
    final related = rawRelated is List
        ? rawRelated.whereType<Map>().map((item) => ServiceModel.fromJson(Map<String, dynamic>.from(item))).toList()
        : <ServiceModel>[];
    final service = json['service'];
    if (service is! Map) throw const ApiException(message: 'Service details are unavailable.');
    return ServiceModel.fromJson(Map<String, dynamic>.from(service), related: related);
  }

  Future<ServiceRequestModel> createRequest({
    required int serviceId,
    required String requestDetails,
    String? scheduledDate,
    String? scheduledTime,
  }) async {
    final payload = await _apiClient.post(
      AppConstants.customerServiceRequestsPath,
      body: {
        'service_id': serviceId,
        'request_details': requestDetails.trim(),
        if (scheduledDate != null && scheduledDate.isNotEmpty) 'scheduled_date': scheduledDate,
        if (scheduledTime != null && scheduledTime.isNotEmpty) 'scheduled_time': scheduledTime,
      },
    );
    return _parseRequest(payload);
  }

  Future<List<ServiceRequestListItemModel>> fetchRequests({String? status}) async {
    final suffix = status == null ? '' : '?status=$status';
    final payload = await _apiClient.get('${AppConstants.customerServiceRequestsPath}$suffix');
    final data = payload['data'];
    if (data is! List) throw const ApiException(message: 'Invalid service requests response.');
    return data.whereType<Map>().map((item) => ServiceRequestListItemModel.fromJson(Map<String, dynamic>.from(item))).toList();
  }

  Future<ServiceRequestModel> fetchRequest(int requestId) async {
    final payload = await _apiClient.get('${AppConstants.customerServiceRequestsPath}/$requestId');
    return _parseRequest(payload);
  }

  Future<ServiceRequestStatusSnapshot> fetchRequestStatus(int requestId) async {
    final payload = await _apiClient.get('${AppConstants.customerServiceRequestsPath}/$requestId/status');
    final data = payload['data'];
    if (data is! Map) throw const ApiException(message: 'Invalid service request status response.');
    final json = Map<String, dynamic>.from(data);
    return ServiceRequestStatusSnapshot(
      id: _asInt(json['id']),
      requestNumber: json['request_number']?.toString() ?? '',
      status: json['request_status']?.toString() ?? 'pending',
      statusLabel: json['status_label']?.toString() ?? 'قيد المراجعة',
      receivedConfirmation: json['received_confirmation'] == true,
      updatedAt: json['updated_at'] == null ? null : DateTime.tryParse(json['updated_at'].toString()),
    );
  }

  Future<ServiceRequestModel> confirmRequest(int requestId) async {
    final payload = await _apiClient.put('${AppConstants.customerServiceRequestsPath}/$requestId/confirm');
    return _parseRequest(payload);
  }

  ServiceRequestModel _parseRequest(Map<String, dynamic> payload) {
    final data = payload['data'];
    if (data is! Map) throw const ApiException(message: 'Invalid service request response.');
    return ServiceRequestModel.fromJson(Map<String, dynamic>.from(data));
  }

  int _asInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
