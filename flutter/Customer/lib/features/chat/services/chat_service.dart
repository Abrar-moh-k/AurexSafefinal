import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../models/chat_model.dart';

class UploadedAttachment {
  const UploadedAttachment({required this.url, required this.name, required this.mimeType});
  final String url;
  final String name;
  final String mimeType;
}

class ChatService {
  ChatService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<ChatThreadModel> openThread({required int vendorId, int? orderId, int? serviceRequestId}) async {
    final payload = await _apiClient.post(AppConstants.customerChatOpenPath, body: {
      'vendor_id': vendorId,
      if (orderId != null) 'order_id': orderId,
      if (serviceRequestId != null) 'service_request_id': serviceRequestId,
    });
    return _parseThread(payload);
  }

  Future<ChatThreadModel> fetchThread(int threadId) async {
    final payload = await _apiClient.get('${AppConstants.customerChatPath}/$threadId');
    return _parseThread(payload);
  }

  Future<ChatMessageModel> sendMessage({required int threadId, String? body, String? messageType, UploadedAttachment? attachment}) async {
    final payload = await _apiClient.post('${AppConstants.customerChatPath}/$threadId/messages', body: {
      if (body != null && body.trim().isNotEmpty) 'body': body.trim(),
      if (messageType != null) 'message_type': messageType,
      if (attachment != null) 'attachment_url': attachment.url,
      if (attachment != null) 'attachment_name': attachment.name,
    });
    final data = payload['data'];
    if (data is! Map) throw const ApiException(message: 'Invalid message response.');
    return ChatMessageModel.fromJson(Map<String, dynamic>.from(data));
  }

  Future<UploadedAttachment> upload(String filePath) async {
    final payload = await _apiClient.postMultipart(AppConstants.customerUploadsPath, filePath: filePath);
    final data = payload['data'];
    if (data is! Map) throw const ApiException(message: 'Invalid upload response.');
    final json = Map<String, dynamic>.from(data);
    return UploadedAttachment(url: json['url']?.toString() ?? '', name: json['name']?.toString() ?? 'attachment', mimeType: json['mime_type']?.toString() ?? 'application/octet-stream');
  }

  ChatThreadModel _parseThread(Map<String, dynamic> payload) {
    final data = payload['data'];
    if (data is! Map) throw const ApiException(message: 'Invalid chat response.');
    return ChatThreadModel.fromJson(Map<String, dynamic>.from(data));
  }
}
