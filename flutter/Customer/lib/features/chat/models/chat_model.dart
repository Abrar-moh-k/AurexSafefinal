class ChatMessageModel {
  const ChatMessageModel({required this.id, required this.senderType, required this.senderId, required this.body, required this.messageType, required this.attachmentUrl, required this.attachmentName, required this.isRead, required this.sentAt});

  final int id;
  final String senderType;
  final int senderId;
  final String? body;
  final String messageType;
  final String? attachmentUrl;
  final String? attachmentName;
  final bool isRead;
  final DateTime? sentAt;

  bool get isCustomer => senderType == 'customer';
  bool get hasAttachment => attachmentUrl != null && attachmentUrl!.isNotEmpty;

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) => ChatMessageModel(
        id: _asInt(json['id']),
        senderType: json['sender_type']?.toString() ?? 'vendor',
        senderId: _asInt(json['sender_id']),
        body: json['body']?.toString(),
        messageType: json['message_type']?.toString() ?? 'text',
        attachmentUrl: json['attachment_url']?.toString(),
        attachmentName: json['attachment_name']?.toString(),
        isRead: json['is_read'] == true,
        sentAt: json['sent_at'] == null ? null : DateTime.tryParse(json['sent_at'].toString()),
      );
}

class ChatThreadModel {
  const ChatThreadModel({required this.id, required this.vendor, required this.orderId, required this.serviceRequestId, required this.unreadCount, required this.messages});

  final int id;
  final Map<String, dynamic> vendor;
  final int? orderId;
  final int? serviceRequestId;
  final int unreadCount;
  final List<ChatMessageModel> messages;

  String get vendorName => vendor['name']?.toString() ?? 'التاجر';
  bool get vendorOnline => vendor['online'] == true;

  factory ChatThreadModel.fromJson(Map<String, dynamic> json) {
    final rawMessages = json['messages'];
    return ChatThreadModel(
      id: _asInt(json['id']),
      vendor: json['vendor'] is Map ? Map<String, dynamic>.from(json['vendor'] as Map) : const {},
      orderId: json['order_id'] == null ? null : _asInt(json['order_id']),
      serviceRequestId: json['service_request_id'] == null ? null : _asInt(json['service_request_id']),
      unreadCount: _asInt(json['unread_count']),
      messages: rawMessages is List ? rawMessages.whereType<Map>().map((item) => ChatMessageModel.fromJson(Map<String, dynamic>.from(item))).toList() : const [],
    );
  }
}

int _asInt(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}
