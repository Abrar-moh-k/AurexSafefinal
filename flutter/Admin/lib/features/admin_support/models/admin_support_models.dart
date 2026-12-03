class AdminSupportPagination {
  const AdminSupportPagination({required this.currentPage, required this.lastPage, required this.perPage, required this.total});
  final int currentPage, lastPage, perPage, total;
  factory AdminSupportPagination.fromJson(dynamic value) {
    final json = _mapSupport(value);
    return AdminSupportPagination(currentPage: _intSupport(json['current_page'], 1), lastPage: _intSupport(json['last_page'], 1), perPage: _intSupport(json['per_page'], 15), total: _intSupport(json['total']));
  }
}

class AdminComplaintStats {
  const AdminComplaintStats({required this.total, required this.pending, required this.underReview, required this.resolved, required this.rejected});
  final int total, pending, underReview, resolved, rejected;
  factory AdminComplaintStats.fromJson(dynamic value) {
    final json = _mapSupport(value);
    return AdminComplaintStats(total: _intSupport(json['total']), pending: _intSupport(json['pending']), underReview: _intSupport(json['under_review']), resolved: _intSupport(json['resolved']), rejected: _intSupport(json['rejected']));
  }
}

class AdminComplaint {
  const AdminComplaint({required this.id, required this.ticketNumber, required this.complaintType, required this.complaintTypeLabel, required this.title, required this.description, required this.status, required this.statusLabel, required this.resolution, required this.customerName, required this.customerPhone, required this.vendorName, required this.orderNumber, required this.serviceRequestNumber, required this.createdAt, required this.reviewedAt, required this.extra});
  final int id;
  final String ticketNumber, complaintType, complaintTypeLabel, title, description, status, statusLabel, resolution, customerName, customerPhone, vendorName, orderNumber, serviceRequestNumber;
  final DateTime? createdAt, reviewedAt;
  final Map<String, dynamic> extra;
  factory AdminComplaint.fromJson(Map<String, dynamic> json) {
    final customer = _mapSupport(json['customer']);
    final vendor = _mapSupport(json['vendor']);
    final order = _mapSupport(json['order']);
    final serviceRequest = _mapSupport(json['service_request']);
    return AdminComplaint(id: _intSupport(json['id']), ticketNumber: _strSupport(json['ticket_number']), complaintType: _strSupport(json['complaint_type'], 'other'), complaintTypeLabel: _strSupport(json['complaint_type_label'], 'أخرى'), title: _strSupport(json['title']), description: _strSupport(json['description']), status: _strSupport(json['status'], 'pending'), statusLabel: _strSupport(json['status_label'], 'قيد الانتظار'), resolution: _strSupport(json['resolution']), customerName: _strSupport(customer['name'], 'عميل غير معروف'), customerPhone: _strSupport(customer['phone']), vendorName: _strSupport(vendor['name'], 'بدون تاجر'), orderNumber: _strSupport(order['order_number']), serviceRequestNumber: _strSupport(serviceRequest['request_number']), createdAt: _dateSupport(json['created_at']), reviewedAt: _dateSupport(json['reviewed_at']), extra: json);
  }
}

class AdminComplaintsPage {
  const AdminComplaintsPage({required this.items, required this.meta, required this.stats});
  final List<AdminComplaint> items;
  final AdminSupportPagination meta;
  final AdminComplaintStats stats;
  factory AdminComplaintsPage.fromJson(Map<String, dynamic> json) => AdminComplaintsPage(items: _listSupport(json['data'], AdminComplaint.fromJson), meta: AdminSupportPagination.fromJson(json['meta']), stats: AdminComplaintStats.fromJson(json['stats']));
}

class AdminChatStats {
  const AdminChatStats({required this.total, required this.unreadThreads, required this.messages, required this.messagesToday});
  final int total, unreadThreads, messages, messagesToday;
  factory AdminChatStats.fromJson(dynamic value) {
    final json = _mapSupport(value);
    return AdminChatStats(total: _intSupport(json['total']), unreadThreads: _intSupport(json['unread_threads']), messages: _intSupport(json['messages']), messagesToday: _intSupport(json['messages_today']));
  }
}

class AdminChatMessage {
  const AdminChatMessage({required this.id, required this.senderType, required this.senderLabel, required this.senderId, required this.body, required this.messageType, required this.attachmentUrl, required this.attachmentName, required this.isRead, required this.sentAt});
  final int id, senderId;
  final String senderType, senderLabel, body, messageType, attachmentUrl, attachmentName;
  final bool isRead;
  final DateTime? sentAt;
  factory AdminChatMessage.fromJson(Map<String, dynamic> json) => AdminChatMessage(id: _intSupport(json['id']), senderType: _strSupport(json['sender_type']), senderLabel: _strSupport(json['sender_label']), senderId: _intSupport(json['sender_id']), body: _strSupport(json['body']), messageType: _strSupport(json['message_type'], 'text'), attachmentUrl: _strSupport(json['attachment_url']), attachmentName: _strSupport(json['attachment_name']), isRead: json['is_read'] == true, sentAt: _dateSupport(json['sent_at']));
}

class AdminChatThread {
  const AdminChatThread({required this.id, required this.customerName, required this.customerPhone, required this.vendorName, required this.orderNumber, required this.serviceRequestNumber, required this.unreadCount, required this.messageCount, required this.lastPreview, required this.lastMessageAt, required this.messages, required this.extra});
  final int id, unreadCount, messageCount;
  final String customerName, customerPhone, vendorName, orderNumber, serviceRequestNumber, lastPreview;
  final DateTime? lastMessageAt;
  final List<AdminChatMessage> messages;
  final Map<String, dynamic> extra;
  factory AdminChatThread.fromJson(Map<String, dynamic> json) {
    final customer = _mapSupport(json['customer']);
    final vendor = _mapSupport(json['vendor']);
    return AdminChatThread(id: _intSupport(json['id']), customerName: _strSupport(customer['name'], 'عميل غير معروف'), customerPhone: _strSupport(customer['phone']), vendorName: _strSupport(vendor['name'], 'بدون تاجر'), orderNumber: _strSupport(json['order_number']), serviceRequestNumber: _strSupport(json['service_request_number']), unreadCount: _intSupport(json['unread_count']), messageCount: _intSupport(json['message_count']), lastPreview: _strSupport(json['last_message_preview']), lastMessageAt: _dateSupport(json['last_message_at']), messages: _listSupport(json['messages'], AdminChatMessage.fromJson), extra: json);
  }
}

class AdminChatPage {
  const AdminChatPage({required this.items, required this.meta, required this.stats});
  final List<AdminChatThread> items;
  final AdminSupportPagination meta;
  final AdminChatStats stats;
  factory AdminChatPage.fromJson(Map<String, dynamic> json) => AdminChatPage(items: _listSupport(json['data'], AdminChatThread.fromJson), meta: AdminSupportPagination.fromJson(json['meta']), stats: AdminChatStats.fromJson(json['stats']));
}

String _strSupport(dynamic value, [String fallback = '']) => value == null || value.toString().isEmpty ? fallback : value.toString();
int _intSupport(dynamic value, [int fallback = 0]) => value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? fallback;
DateTime? _dateSupport(dynamic value) => value == null ? null : DateTime.tryParse(value.toString());
Map<String, dynamic> _mapSupport(dynamic value) => value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
List<T> _listSupport<T>(dynamic value, T Function(Map<String, dynamic>) parser) => value is List ? value.whereType<Map>().map((item) => parser(Map<String, dynamic>.from(item))).toList() : <T>[];
