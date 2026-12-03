class DeliveryStatusLog {
  const DeliveryStatusLog({
    required this.id,
    this.fromStatus,
    required this.toStatus,
    this.notes,
    this.createdAt,
  });

  final int id;
  final String? fromStatus;
  final String toStatus;
  final String? notes;
  final String? createdAt;

  factory DeliveryStatusLog.fromJson(Map<String, dynamic> json) =>
      DeliveryStatusLog(
        id: (json['id'] as num?)?.toInt() ?? 0,
        fromStatus: json['from_status']?.toString(),
        toStatus: (json['to_status'] ?? '').toString(),
        notes: json['notes']?.toString(),
        createdAt: json['created_at']?.toString(),
      );
}

class DeliveryProof {
  const DeliveryProof({
    this.recipientName,
    this.notes,
    this.proofImageUrl,
    this.deliveredAt,
  });

  final String? recipientName;
  final String? notes;
  final String? proofImageUrl;
  final String? deliveredAt;

  factory DeliveryProof.fromJson(Map<String, dynamic> json) => DeliveryProof(
        recipientName: json['recipient_name']?.toString(),
        notes: json['notes']?.toString(),
        proofImageUrl: json['proof_image_url']?.toString(),
        deliveredAt: json['delivered_at']?.toString(),
      );
}

class DeliveryRatingInfo {
  const DeliveryRatingInfo({
    required this.rating,
    this.comment,
    this.createdAt,
  });

  final int rating;
  final String? comment;
  final String? createdAt;

  factory DeliveryRatingInfo.fromJson(Map<String, dynamic> json) =>
      DeliveryRatingInfo(
        rating: (json['rating'] as num?)?.toInt() ?? 0,
        comment: json['comment']?.toString(),
        createdAt: json['created_at']?.toString(),
      );
}

class DeliveryModel {
  const DeliveryModel({
    required this.id,
    required this.orderId,
    required this.orderNumber,
    required this.status,
    required this.customerName,
    this.customerPhone,
    this.vendorName,
    this.vendorPhone,
    this.paymentMethod,
    this.orderTotal = 0,
    required this.deliveryFee,
    this.pickupAddress,
    this.deliveryAddress,
    this.pickupLatitude,
    this.pickupLongitude,
    this.deliveryLatitude,
    this.deliveryLongitude,
    this.notes,
    this.distanceKm,
    this.estimatedMinutes,
    this.itemsCount = 0,
    this.createdAt,
    this.assignedAt,
    this.pickedUpAt,
    this.arrivedAt,
    this.deliveredAt,
    this.statusLogs = const [],
    this.proof,
    this.rating,
  });

  final int id;
  final int orderId;
  final String orderNumber;
  final String status;
  final String customerName;
  final String? customerPhone;
  final String? vendorName;
  final String? vendorPhone;
  final String? paymentMethod;
  final double orderTotal;
  final double deliveryFee;
  final String? pickupAddress;
  final String? deliveryAddress;
  final double? pickupLatitude;
  final double? pickupLongitude;
  final double? deliveryLatitude;
  final double? deliveryLongitude;
  final String? notes;
  final double? distanceKm;
  final int? estimatedMinutes;
  final int itemsCount;
  final String? createdAt;
  final String? assignedAt;
  final String? pickedUpAt;
  final String? arrivedAt;
  final String? deliveredAt;
  final List<DeliveryStatusLog> statusLogs;
  final DeliveryProof? proof;
  final DeliveryRatingInfo? rating;

  bool get isCashOnDelivery => paymentMethod == 'cash_on_delivery';
  bool get isCompleted =>
      status == 'delivered' || status == 'failed' || status == 'cancelled';
  bool get isActive => !isCompleted;

  static String? _formatAddress(dynamic value) {
    if (value == null) return null;
    if (value is String) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }
    if (value is Map) {
      final parts = [
        value['city'],
        value['area'],
        value['street'],
        value['address_line'],
        value['details'],
      ]
          .where((part) => part != null && part.toString().trim().isNotEmpty)
          .map((part) => part.toString().trim())
          .toList();
      return parts.isEmpty ? null : parts.join(' - ');
    }
    return value.toString();
  }

  factory DeliveryModel.fromJson(Map<String, dynamic> json) {
    final order = json['order'] is Map
        ? Map<String, dynamic>.from(json['order'] as Map)
        : const <String, dynamic>{};
    final customer = order['customer'] is Map
        ? Map<String, dynamic>.from(order['customer'] as Map)
        : const <String, dynamic>{};
    final vendor = json['vendor'] is Map
        ? Map<String, dynamic>.from(json['vendor'] as Map)
        : const <String, dynamic>{};
    final rawLogs =
        json['status_logs'] is List ? json['status_logs'] as List : const [];
    final rawProof = json['proof'] is Map
        ? Map<String, dynamic>.from(json['proof'] as Map)
        : null;
    final rawRating = json['rating'] is Map
        ? Map<String, dynamic>.from(json['rating'] as Map)
        : null;

    return DeliveryModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      orderId: (json['order_id'] as num?)?.toInt() ??
          (order['id'] as num?)?.toInt() ??
          0,
      orderNumber: (order['order_number'] ??
              json['order_number'] ??
              '#${json['id'] ?? 0}')
          .toString(),
      status: (json['status'] ?? 'assigned').toString(),
      customerName:
          (customer['name'] ?? json['customer_name'] ?? 'عميل AurexSafe')
              .toString(),
      customerPhone: (customer['phone'] ?? json['customer_phone'])?.toString(),
      vendorName:
          (vendor['store_name'] ?? vendor['name'] ?? json['vendor_name'])
              ?.toString(),
      vendorPhone: (vendor['phone'] ?? json['vendor_phone'])?.toString(),
      paymentMethod:
          (order['payment_method'] ?? json['payment_method'])?.toString(),
      orderTotal:
          double.tryParse('${order['total'] ?? json['order_total'] ?? 0}') ?? 0,
      deliveryFee: double.tryParse('${json['delivery_fee'] ?? 0}') ?? 0,
      pickupAddress: _formatAddress(json['pickup_address']),
      deliveryAddress: _formatAddress(json['delivery_address']),
      pickupLatitude: double.tryParse('${json['pickup_latitude'] ?? ''}'),
      pickupLongitude: double.tryParse('${json['pickup_longitude'] ?? ''}'),
      deliveryLatitude: double.tryParse('${json['delivery_latitude'] ?? ''}'),
      deliveryLongitude: double.tryParse('${json['delivery_longitude'] ?? ''}'),
      notes: json['notes']?.toString(),
      distanceKm: double.tryParse('${json['distance_km'] ?? ''}'),
      estimatedMinutes: (json['estimated_minutes'] as num?)?.toInt(),
      itemsCount: (json['items_count'] as num?)?.toInt() ?? 0,
      createdAt: json['created_at']?.toString(),
      assignedAt: json['assigned_at']?.toString(),
      pickedUpAt: json['picked_up_at']?.toString(),
      arrivedAt: json['arrived_at']?.toString(),
      deliveredAt: json['delivered_at']?.toString(),
      statusLogs: rawLogs
          .whereType<Map>()
          .map((e) => DeliveryStatusLog.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      proof: rawProof != null ? DeliveryProof.fromJson(rawProof) : null,
      rating: rawRating != null ? DeliveryRatingInfo.fromJson(rawRating) : null,
    );
  }
}

class DeliveryDashboard {
  const DeliveryDashboard({
    required this.assigned,
    required this.completed,
    required this.failed,
    required this.earnings,
    required this.isAvailable,
    this.todayEarnings = 0,
    this.weekEarnings = 0,
    this.monthEarnings = 0,
    this.pendingEarnings = 0,
    this.paidEarnings = 0,
    this.availableBalance = 0,
    this.todayDeliveries = 0,
    this.totalDeliveries = 0,
    this.completionRate = 100,
    this.onTimeRate = 100,
    this.ratingAverage = 0,
    this.ratingsCount = 0,
    this.unreadNotifications = 0,
    this.hasActiveShift = false,
    this.activeShiftTitle,
    this.documentsApproved = true,
    this.documentsMessage,
    this.currentTask,
  });

  final int assigned;
  final int completed;
  final int failed;
  final double earnings;
  final bool isAvailable;
  final double todayEarnings;
  final double weekEarnings;
  final double monthEarnings;
  final double pendingEarnings;
  final double paidEarnings;
  final double availableBalance;
  final int todayDeliveries;
  final int totalDeliveries;
  final double completionRate;
  final double onTimeRate;
  final double ratingAverage;
  final int ratingsCount;
  final int unreadNotifications;
  final bool hasActiveShift;
  final String? activeShiftTitle;
  final bool documentsApproved;
  final String? documentsMessage;
  final DeliveryModel? currentTask;

  factory DeliveryDashboard.fromJson(Map<String, dynamic> json) {
    final activeShift = json['active_shift'] is Map
        ? Map<String, dynamic>.from(json['active_shift'] as Map)
        : null;
    final rawCurrentTask = json['current_task'] is Map
        ? Map<String, dynamic>.from(json['current_task'] as Map)
        : null;
    final docsEligible = json['documents_eligible'];

    return DeliveryDashboard(
      assigned: (json['assigned'] as num?)?.toInt() ?? 0,
      completed: (json['completed'] as num?)?.toInt() ?? 0,
      failed: (json['failed'] as num?)?.toInt() ?? 0,
      earnings: double.tryParse('${json['earnings'] ?? 0}') ?? 0,
      isAvailable: json['is_available'] == true,
      todayEarnings: double.tryParse('${json['today_earnings'] ?? 0}') ?? 0,
      weekEarnings: double.tryParse('${json['week_earnings'] ?? 0}') ?? 0,
      monthEarnings: double.tryParse('${json['month_earnings'] ?? 0}') ?? 0,
      pendingEarnings: double.tryParse('${json['pending_earnings'] ?? 0}') ?? 0,
      paidEarnings: double.tryParse('${json['paid_earnings'] ?? 0}') ?? 0,
      availableBalance:
          double.tryParse('${json['available_balance'] ?? 0}') ?? 0,
      todayDeliveries: (json['today_deliveries'] as num?)?.toInt() ?? 0,
      totalDeliveries: (json['total_deliveries'] as num?)?.toInt() ?? 0,
      completionRate:
          double.tryParse('${json['completion_rate'] ?? 100}') ?? 100,
      onTimeRate: double.tryParse('${json['on_time_rate'] ?? 100}') ?? 100,
      ratingAverage: double.tryParse('${json['rating_average'] ?? 0}') ?? 0,
      ratingsCount: (json['ratings_count'] as num?)?.toInt() ?? 0,
      unreadNotifications: (json['unread_notifications'] as num?)?.toInt() ?? 0,
      hasActiveShift: json['has_active_shift'] == true || activeShift != null,
      activeShiftTitle: activeShift?['title']?.toString(),
      documentsApproved: docsEligible is bool ? docsEligible : true,
      documentsMessage: json['documents_message']?.toString(),
      currentTask: rawCurrentTask != null
          ? DeliveryModel.fromJson(rawCurrentTask)
          : null,
    );
  }
}

class DeliveryChatMessage {
  const DeliveryChatMessage({
    required this.id,
    required this.sender,
    required this.body,
    this.intent,
    this.createdAt,
  });

  final int id;
  final String sender;
  final String body;
  final String? intent;
  final String? createdAt;

  bool get isBot => sender == 'bot';

  factory DeliveryChatMessage.fromJson(Map<String, dynamic> json) =>
      DeliveryChatMessage(
        id: (json['id'] as num?)?.toInt() ?? 0,
        sender: (json['sender'] ?? 'delivery').toString(),
        body: (json['body'] ?? '').toString(),
        intent: json['intent']?.toString(),
        createdAt: json['created_at']?.toString(),
      );
}

class DeliveryDriverProfile {
  const DeliveryDriverProfile({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.status,
    this.statusReason,
    this.applicationNumber,
    this.submittedAt,
    this.driverStatus,
    this.city,
    this.area,
    this.vehicleType,
    this.vehicleNumber,
    this.vehicleMake,
    this.vehicleModel,
    this.vehicleYear,
    this.vehicleColor,
    this.payoutMethod,
    this.payoutAccountMasked,
    this.isAvailable = false,
  });

  final int id;
  final String name;
  final String email;
  final String phone;
  final String status;
  final String? statusReason;
  final String? applicationNumber;
  final String? submittedAt;
  final String? driverStatus;
  final String? city;
  final String? area;
  final String? vehicleType;
  final String? vehicleNumber;
  final String? vehicleMake;
  final String? vehicleModel;
  final int? vehicleYear;
  final String? vehicleColor;
  final String? payoutMethod;
  final String? payoutAccountMasked;
  final bool isAvailable;

  String get effectiveStatus => driverStatus ?? status;

  factory DeliveryDriverProfile.fromJson(Map<String, dynamic> json) {
    final driver = json['delivery_driver'] is Map
        ? Map<String, dynamic>.from(json['delivery_driver'] as Map)
        : (json['driver'] is Map
            ? Map<String, dynamic>.from(json['driver'] as Map)
            : const <String, dynamic>{});
    final identity = driver['identity_data'] is Map
        ? Map<String, dynamic>.from(driver['identity_data'] as Map)
        : const <String, dynamic>{};

    return DeliveryDriverProfile(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      status: (json['status'] ?? 'pending').toString(),
      statusReason: json['status_reason']?.toString(),
      applicationNumber:
          (driver['application_number'] ?? json['application_number'])
              ?.toString(),
      submittedAt: (driver['created_at'] ?? json['created_at'])?.toString(),
      driverStatus: driver['status']?.toString(),
      city: (driver['city'] ?? json['city'])?.toString(),
      area: (driver['area'] ?? json['area'])?.toString(),
      vehicleType: (driver['vehicle_type'] ?? json['vehicle_type'])?.toString(),
      vehicleNumber:
          (driver['vehicle_number'] ?? json['vehicle_number'])?.toString(),
      vehicleMake:
          (identity['vehicle_make'] ?? driver['vehicle_make'])?.toString(),
      vehicleModel:
          (identity['vehicle_model'] ?? driver['vehicle_model'])?.toString(),
      vehicleYear: int.tryParse(
          '${identity['vehicle_year'] ?? driver['vehicle_year'] ?? ''}'),
      vehicleColor:
          (identity['vehicle_color'] ?? driver['vehicle_color'])?.toString(),
      payoutMethod:
          (identity['payout_method'] ?? driver['payout_method'])?.toString(),
      payoutAccountMasked:
          (identity['payout_account_masked'] ?? driver['payout_account_masked'])
              ?.toString(),
      isAvailable: driver['is_available'] == true,
    );
  }
}
