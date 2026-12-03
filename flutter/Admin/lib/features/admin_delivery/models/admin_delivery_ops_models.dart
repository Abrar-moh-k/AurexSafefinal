/// Models for the admin delivery operations console.
///
/// Every field below maps 1:1 to the payload produced by
/// `AdminDeliveryOpsController` (`GET /admin/delivery/*`) — no client-side
/// invention, so the console never renders a value the backend does not own.

class OpsPage<T> {
  const OpsPage({required this.items, this.currentPage = 1, this.lastPage = 1, this.total = 0, this.meta = const <String, dynamic>{}});

  final List<T> items;
  final int currentPage;
  final int lastPage;
  final int total;
  final Map<String, dynamic> meta;

  bool get hasMore => currentPage < lastPage;

  static OpsPage<T> fromJson<T>(Map<String, dynamic> payload, T Function(Map<String, dynamic>) parse) {
    final raw = payload['data'];
    final meta = payload['meta'] is Map<String, dynamic> ? payload['meta'] as Map<String, dynamic> : <String, dynamic>{};
    return OpsPage<T>(
      items: raw is List
          ? raw.whereType<Map>().map((item) => parse(Map<String, dynamic>.from(item))).toList()
          : <T>[],
      currentPage: (meta['current_page'] as num?)?.toInt() ?? 1,
      lastPage: (meta['last_page'] as num?)?.toInt() ?? 1,
      total: (meta['total'] as num?)?.toInt() ?? 0,
      meta: meta,
    );
  }
}

DateTime? _date(Object? value) => value == null ? null : DateTime.tryParse(value.toString())?.toLocal();

class AdminShiftModel {
  const AdminShiftModel({
    required this.id,
    required this.status,
    this.zone,
    this.startAt,
    this.endAt,
    this.statusLabel,
    this.driverName,
    this.driverPhone,
    this.durationHours,
  });

  final int id;
  final String status;
  final String? zone;
  final DateTime? startAt;
  final DateTime? endAt;
  final String? statusLabel;
  final String? driverName;
  final String? driverPhone;
  final double? durationHours;

  bool get isLive => status == 'in_progress';

  factory AdminShiftModel.fromJson(Map<String, dynamic> json) => AdminShiftModel(
        id: (json['id'] as num?)?.toInt() ?? 0,
        status: json['status']?.toString() ?? '',
        zone: json['zone']?.toString(),
        startAt: _date(json['start_at']),
        endAt: _date(json['end_at']),
        statusLabel: json['status_label']?.toString(),
        driverName: json['driver_name']?.toString(),
        driverPhone: json['driver_phone']?.toString(),
        durationHours: (json['duration_hours'] as num?)?.toDouble(),
      );
}

class AdminDocumentModel {
  const AdminDocumentModel({
    required this.id,
    required this.documentType,
    required this.reviewStatus,
    this.documentTypeLabel,
    this.reviewStatusLabel,
    this.driverId,
    this.driverName,
    this.driverPhone,
    this.number,
    this.fileUrl,
    this.expiresAt,
    this.rejectionReason,
    this.isExpired = false,
    this.expiresSoon = false,
    this.createdAt,
  });

  final int id;
  final String documentType;
  final String reviewStatus;
  final String? documentTypeLabel;
  final String? reviewStatusLabel;
  final int? driverId;
  final String? driverName;
  final String? driverPhone;
  final String? number;
  final String? fileUrl;
  final DateTime? expiresAt;
  final String? rejectionReason;
  final bool isExpired;
  final bool expiresSoon;
  final DateTime? createdAt;

  bool get isPending => reviewStatus == 'pending';

  factory AdminDocumentModel.fromJson(Map<String, dynamic> json) => AdminDocumentModel(
        id: (json['id'] as num?)?.toInt() ?? 0,
        documentType: json['document_type']?.toString() ?? '',
        reviewStatus: json['review_status']?.toString() ?? 'pending',
        documentTypeLabel: json['document_type_label']?.toString(),
        reviewStatusLabel: json['review_status_label']?.toString(),
        driverId: (json['driver_id'] as num?)?.toInt(),
        driverName: json['driver_name']?.toString(),
        driverPhone: json['driver_phone']?.toString(),
        number: json['document_number']?.toString(),
        fileUrl: json['file_url']?.toString(),
        expiresAt: _date(json['expires_at']),
        rejectionReason: json['rejection_reason']?.toString(),
        isExpired: json['is_expired'] == true,
        expiresSoon: json['expires_soon'] == true,
        createdAt: _date(json['created_at']),
      );
}

class AdminSafetyIncidentModel {
  const AdminSafetyIncidentModel({
    required this.id,
    required this.status,
    required this.incidentType,
    this.incidentTypeLabel,
    this.driverId,
    this.driverName,
    this.driverPhone,
    this.description,
    this.latitude,
    this.longitude,
    this.deliveryId,
    this.hasAttachment = false,
    this.createdAt,
  });

  final int id;
  final String status;
  final String incidentType;
  final String? incidentTypeLabel;
  final int? driverId;
  final String? driverName;
  final String? driverPhone;
  final String? description;
  final double? latitude;
  final double? longitude;
  final int? deliveryId;
  final bool hasAttachment;
  final DateTime? createdAt;

  bool get isOpen => status == 'open' || status == 'investigating';

  factory AdminSafetyIncidentModel.fromJson(Map<String, dynamic> json) => AdminSafetyIncidentModel(
        id: (json['id'] as num?)?.toInt() ?? 0,
        status: json['status']?.toString() ?? '',
        incidentType: json['incident_type']?.toString() ?? '',
        incidentTypeLabel: json['incident_type_label']?.toString(),
        driverId: (json['driver_id'] as num?)?.toInt(),
        driverName: json['driver_name']?.toString(),
        driverPhone: json['driver_phone']?.toString(),
        description: json['description']?.toString(),
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        deliveryId: (json['delivery_id'] as num?)?.toInt(),
        hasAttachment: json['has_attachment'] == true,
        createdAt: _date(json['created_at']),
      );
}

class AdminTicketMessageModel {
  const AdminTicketMessageModel({required this.id, required this.senderType, required this.message, this.createdAt});

  final int id;
  final String senderType;
  final String message;
  final DateTime? createdAt;

  bool get fromAdmin => senderType == 'admin';

  factory AdminTicketMessageModel.fromJson(Map<String, dynamic> json) => AdminTicketMessageModel(
        id: (json['id'] as num?)?.toInt() ?? 0,
        senderType: json['sender_type']?.toString() ?? '',
        message: json['message']?.toString() ?? '',
        createdAt: _date(json['created_at']),
      );
}

class AdminSupportTicketModel {
  const AdminSupportTicketModel({
    required this.id,
    required this.status,
    this.ticketNumber,
    this.category,
    this.categoryLabel,
    this.statusLabel,
    this.subject,
    this.description,
    this.priority,
    this.driverId,
    this.driverName,
    this.deliveryId,
    this.messagesCount = 0,
    this.messages = const <AdminTicketMessageModel>[],
    this.createdAt,
  });

  final int id;
  final String status;
  final String? ticketNumber;
  final String? category;
  final String? categoryLabel;
  final String? statusLabel;
  final String? subject;
  final String? description;
  final String? priority;
  final int? driverId;
  final String? driverName;
  final int? deliveryId;
  final int messagesCount;
  final List<AdminTicketMessageModel> messages;
  final DateTime? createdAt;

  bool get isOpen => status == 'open' || status == 'in_progress';

  factory AdminSupportTicketModel.fromJson(Map<String, dynamic> json) => AdminSupportTicketModel(
        id: (json['id'] as num?)?.toInt() ?? 0,
        status: json['status']?.toString() ?? '',
        ticketNumber: json['ticket_number']?.toString(),
        category: json['category']?.toString(),
        categoryLabel: json['category_label']?.toString(),
        statusLabel: json['status_label']?.toString(),
        subject: json['subject']?.toString(),
        description: json['description']?.toString(),
        priority: json['priority']?.toString(),
        driverId: (json['driver_id'] as num?)?.toInt(),
        driverName: json['driver_name']?.toString(),
        deliveryId: (json['delivery_id'] as num?)?.toInt(),
        messagesCount: (json['messages_count'] as num?)?.toInt() ?? 0,
        messages: json['messages'] is List
            ? (json['messages'] as List)
                .whereType<Map>()
                .map((item) => AdminTicketMessageModel.fromJson(Map<String, dynamic>.from(item)))
                .toList()
            : const <AdminTicketMessageModel>[],
        createdAt: _date(json['created_at']),
      );
}

class AdminPayoutModel {
  const AdminPayoutModel({
    required this.id,
    required this.status,
    required this.amount,
    required this.fee,
    required this.netAmount,
    this.statusLabel,
    this.driverId,
    this.driverName,
    this.driverPhone,
    this.method,
    this.reference,
    this.failureReason,
    this.requestedAt,
    this.processedAt,
  });

  final int id;
  final String status;
  final double amount;
  final double fee;
  final double netAmount;
  final String? statusLabel;
  final int? driverId;
  final String? driverName;
  final String? driverPhone;
  final String? method;
  final String? reference;
  final String? failureReason;
  final DateTime? requestedAt;
  final DateTime? processedAt;

  bool get isPending => status == 'pending' || status == 'processing';

  factory AdminPayoutModel.fromJson(Map<String, dynamic> json) => AdminPayoutModel(
        id: (json['id'] as num?)?.toInt() ?? 0,
        status: json['status']?.toString() ?? '',
        amount: (json['amount'] as num?)?.toDouble() ?? 0,
        fee: (json['fee'] as num?)?.toDouble() ?? 0,
        netAmount: (json['net_amount'] as num?)?.toDouble() ?? 0,
        statusLabel: json['status_label']?.toString(),
        driverId: (json['driver_id'] as num?)?.toInt(),
        driverName: json['driver_name']?.toString(),
        driverPhone: json['driver_phone']?.toString(),
        method: json['payment_method']?.toString(),
        reference: json['reference']?.toString(),
        failureReason: json['failure_reason']?.toString(),
        requestedAt: _date(json['requested_at']),
        processedAt: _date(json['processed_at']),
      );
}

class AdminRewardModel {
  const AdminRewardModel({
    required this.id,
    required this.title,
    required this.amount,
    this.driverId,
    this.driverName,
    this.type,
    this.progress = 0,
    this.target = 0,
    this.status,
    this.awardedAt,
  });

  final int id;
  final String title;
  final double amount;
  final int? driverId;
  final String? driverName;
  final String? type;
  final double progress;
  final double target;
  final String? status;
  final DateTime? awardedAt;

  factory AdminRewardModel.fromJson(Map<String, dynamic> json) => AdminRewardModel(
        id: (json['id'] as num?)?.toInt() ?? 0,
        title: json['title']?.toString() ?? '',
        amount: (json['amount'] as num?)?.toDouble() ?? 0,
        driverId: (json['driver_id'] as num?)?.toInt(),
        driverName: json['driver_name']?.toString(),
        type: json['type']?.toString(),
        progress: (json['progress'] as num?)?.toDouble() ?? 0,
        target: (json['target'] as num?)?.toDouble() ?? 0,
        status: json['status']?.toString(),
        awardedAt: _date(json['awarded_at']),
      );

  double get ratio => target <= 0 ? 0 : (progress / target).clamp(0, 1).toDouble();
}
