class AdminDeliveryModel {
  const AdminDeliveryModel({required this.id, required this.orderNumber, required this.status, required this.statusLabel, this.driverName, this.customerName, this.deliveryAddress, this.orderId});

  final int id;
  final int? orderId;
  final String orderNumber;
  final String status;
  final String statusLabel;
  final String? driverName;
  final String? customerName;
  final dynamic deliveryAddress;

  factory AdminDeliveryModel.fromJson(Map<String, dynamic> json) {
    final order = json['order'] is Map<String, dynamic> ? json['order'] as Map<String, dynamic> : <String, dynamic>{};
    final customer = order['customer'] is Map<String, dynamic> ? order['customer'] as Map<String, dynamic> : <String, dynamic>{};
    final driver = json['driver'] is Map<String, dynamic> ? json['driver'] as Map<String, dynamic> : <String, dynamic>{};
    final flatCustomer = json['customer'] is Map<String, dynamic> ? json['customer'] as Map<String, dynamic> : <String, dynamic>{};
    return AdminDeliveryModel(id: (json['id'] as num?)?.toInt() ?? 0, orderId: (json['order_id'] as num?)?.toInt() ?? (order['id'] as num?)?.toInt(), orderNumber: json['order_number']?.toString() ?? order['order_number']?.toString() ?? 'طلب', status: json['status']?.toString() ?? '', statusLabel: json['status_label']?.toString() ?? json['status']?.toString() ?? '', driverName: driver['name']?.toString() ?? json['driver_name']?.toString(), customerName: customer['name']?.toString() ?? flatCustomer['name']?.toString(), deliveryAddress: json['delivery_address'] ?? order['delivery_address']);
  }
}

class AdminDeliveryDriverModel {
  const AdminDeliveryDriverModel({required this.id, required this.name, required this.status, required this.isAvailable, this.phone});
  final int id;
  final String name;
  final String status;
  final bool isAvailable;
  final String? phone;

  factory AdminDeliveryDriverModel.fromJson(Map<String, dynamic> json) => AdminDeliveryDriverModel(id: (json['id'] as num?)?.toInt() ?? 0, name: json['name']?.toString() ?? 'مندوب', status: json['status']?.toString() ?? '', isAvailable: json['is_available'] == true, phone: json['phone']?.toString());
}
