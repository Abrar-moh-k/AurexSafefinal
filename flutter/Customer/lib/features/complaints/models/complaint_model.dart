/// One entry in a complaint timeline.
class ComplaintUpdateModel {
  const ComplaintUpdateModel({
    required this.id,
    required this.status,
    required this.statusLabel,
    this.note,
    this.actorType,
    this.createdAt,
  });

  final int id;
  final String status;
  final String statusLabel;
  final String? note;
  final String? actorType;
  final DateTime? createdAt;

  bool get isAdmin => actorType == 'admin';

  factory ComplaintUpdateModel.fromJson(Map<String, dynamic> json) => ComplaintUpdateModel(
        id: _asInt(json['id']),
        status: json['status']?.toString() ?? 'pending',
        statusLabel: json['status_label']?.toString() ?? ComplaintModel.statusLabelFor(json['status']?.toString()),
        note: json['note']?.toString(),
        actorType: json['actor_type']?.toString(),
        createdAt: json['created_at'] == null ? null : DateTime.tryParse(json['created_at'].toString()),
      );
}

class ComplaintModel {
  const ComplaintModel({
    required this.id,
    required this.ticketNumber,
    required this.complaintType,
    required this.title,
    required this.description,
    required this.attachmentUrl,
    required this.attachmentName,
    required this.status,
    required this.statusLabel,
    required this.orderId,
    required this.serviceRequestId,
    required this.orderNumber,
    required this.serviceRequestNumber,
    required this.resolution,
    required this.createdAt,
    this.typeLabel,
    this.preferredContact,
    this.updatedAt,
    this.reviewedAt,
    this.updates = const <ComplaintUpdateModel>[],
  });

  final int id;
  final String ticketNumber;
  final String complaintType;
  final String title;
  final String description;
  final String? attachmentUrl;
  final String? attachmentName;
  final String status;
  final String statusLabel;
  final int? orderId;
  final int? serviceRequestId;
  final String? orderNumber;
  final String? serviceRequestNumber;
  final String? resolution;
  final DateTime? createdAt;
  final String? typeLabel;
  final String? preferredContact;
  final DateTime? updatedAt;
  final DateTime? reviewedAt;
  final List<ComplaintUpdateModel> updates;

  bool get isClosed => status == 'resolved' || status == 'rejected';
  bool get hasAttachment => (attachmentUrl ?? '').isNotEmpty;

  String get relatedReference {
    if ((orderNumber ?? '').isNotEmpty) return orderNumber!;
    if ((serviceRequestNumber ?? '').isNotEmpty) return serviceRequestNumber!;
    if (orderId != null) return '#ORD-$orderId';
    if (serviceRequestId != null) return '#SRV-$serviceRequestId';
    return '';
  }

  static String statusLabelFor(String? status) => switch (status) {
        'under_review' => 'قيد المراجعة',
        'resolved' => 'تم الحل',
        'rejected' => 'مرفوضة',
        _ => 'قيد الانتظار',
      };

  static String typeLabelFor(String? type) => switch (type) {
        'product' => 'مشكلة في منتج',
        'service' => 'مشكلة في خدمة',
        'delivery' => 'تأخر في التوصيل',
        'courier' => 'مشكلة مع المندوب',
        'payment' => 'مشكلة في الدفع',
        'vendor' => 'مشكلة مع التاجر',
        'technical' => 'مشكلة تقنية',
        'account' => 'مشكلة في الحساب',
        _ => 'شكوى أخرى',
      };

  factory ComplaintModel.fromJson(Map<String, dynamic> json) => ComplaintModel(
        id: _asInt(json['id']),
        ticketNumber: json['ticket_number']?.toString() ?? '',
        complaintType: json['complaint_type']?.toString() ?? 'other',
        title: json['title']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
        attachmentUrl: json['attachment_url']?.toString(),
        attachmentName: json['attachment_name']?.toString(),
        status: json['status']?.toString() ?? 'pending',
        statusLabel: json['status_label']?.toString() ?? statusLabelFor(json['status']?.toString()),
        orderId: json['order_id'] == null ? null : _asInt(json['order_id']),
        serviceRequestId: json['service_request_id'] == null ? null : _asInt(json['service_request_id']),
        orderNumber: json['order_number']?.toString(),
        serviceRequestNumber: json['service_request_number']?.toString(),
        resolution: json['resolution']?.toString(),
        createdAt: json['created_at'] == null ? null : DateTime.tryParse(json['created_at'].toString()),
        typeLabel: json['complaint_type_label']?.toString() ?? typeLabelFor(json['complaint_type']?.toString()),
        preferredContact: json['preferred_contact']?.toString(),
        updatedAt: json['updated_at'] == null ? null : DateTime.tryParse(json['updated_at'].toString()),
        reviewedAt: json['reviewed_at'] == null ? null : DateTime.tryParse(json['reviewed_at'].toString()),
        updates: (json['updates'] is List)
            ? (json['updates'] as List)
                .whereType<Map>()
                .map((item) => ComplaintUpdateModel.fromJson(Map<String, dynamic>.from(item)))
                .toList()
            : const <ComplaintUpdateModel>[],
      );
}

int _asInt(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}
