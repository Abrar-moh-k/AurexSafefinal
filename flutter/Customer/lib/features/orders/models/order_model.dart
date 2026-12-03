class OrderStatusStep {
  const OrderStatusStep({required this.key, required this.label, required this.completed, required this.current});

  final String key;
  final String label;
  final bool completed;
  final bool current;

  factory OrderStatusStep.fromJson(Map<String, dynamic> json) {
    return OrderStatusStep(
      key: json['key']?.toString() ?? 'pending',
      label: json['label']?.toString() ?? 'قيد المراجعة',
      completed: json['completed'] == true,
      current: json['current'] == true,
    );
  }
}

class OrderItemModel {
  const OrderItemModel({
    required this.id,
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
    required this.imageUrl,
    required this.vendorName,
  });

  final int id;
  final int? productId;
  final String productName;
  final int quantity;
  final double unitPrice;
  final double lineTotal;
  final String? imageUrl;
  final String vendorName;

  factory OrderItemModel.fromJson(Map<String, dynamic> json) {
    final vendor = json['vendor'];
    return OrderItemModel(
      id: _asInt(json['id']),
      productId: json['product_id'] == null ? null : _asInt(json['product_id']),
      productName: json['product_name']?.toString() ?? '',
      quantity: _asInt(json['quantity']),
      unitPrice: _asDouble(json['unit_price']),
      lineTotal: _asDouble(json['line_total']),
      imageUrl: json['image_url']?.toString(),
      vendorName: vendor is Map ? vendor['name']?.toString() ?? 'AurexSafe Vendor' : 'AurexSafe Vendor',
    );
  }
}

class OrderModel {
  const OrderModel({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.statusLabel,
    required this.statusSteps,
    required this.customer,
    required this.deliveryAddress,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.notes,
    required this.subtotal,
    required this.shippingFee,
    required this.tax,
    required this.discount,
    required this.total,
    required this.itemCount,
    required this.placedAt,
    required this.updatedAt,
    required this.items,
  });

  final int id;
  final String orderNumber;
  final String status;
  final String statusLabel;
  final List<OrderStatusStep> statusSteps;
  final Map<String, dynamic> customer;
  final Map<String, dynamic> deliveryAddress;
  final String paymentMethod;
  final String paymentStatus;
  final String? notes;
  final double subtotal;
  final double shippingFee;
  final double tax;
  final double discount;
  final double total;
  final int itemCount;
  final DateTime? placedAt;
  final DateTime? updatedAt;
  final List<OrderItemModel> items;

  OrderModel copyWithStatus({required String nextStatus, required String nextStatusLabel, DateTime? nextUpdatedAt}) {
    final statusOrder = ['pending', 'accepted', 'processing', 'shipped', 'delivered'];
    final currentIndex = statusOrder.indexOf(nextStatus);
    final nextSteps = statusSteps.map((step) {
      final stepIndex = statusOrder.indexOf(step.key);
      return OrderStatusStep(
        key: step.key,
        label: step.label,
        completed: stepIndex <= currentIndex,
        current: step.key == nextStatus,
      );
    }).toList();
    return OrderModel(
      id: id,
      orderNumber: orderNumber,
      status: nextStatus,
      statusLabel: nextStatusLabel,
      statusSteps: nextSteps,
      customer: customer,
      deliveryAddress: deliveryAddress,
      paymentMethod: paymentMethod,
      paymentStatus: paymentStatus,
      notes: notes,
      subtotal: subtotal,
      shippingFee: shippingFee,
      tax: tax,
      discount: discount,
      total: total,
      itemCount: itemCount,
      placedAt: placedAt,
      updatedAt: nextUpdatedAt ?? updatedAt,
      items: items,
    );
  }

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    final rawSteps = json['status_steps'];
    final rawItems = json['items'];
    return OrderModel(
      id: _asInt(json['id']),
      orderNumber: json['order_number']?.toString() ?? '',
      status: json['status']?.toString() ?? 'pending',
      statusLabel: json['status_label']?.toString() ?? 'قيد المراجعة',
      statusSteps: rawSteps is List
          ? rawSteps.whereType<Map>().map((step) => OrderStatusStep.fromJson(Map<String, dynamic>.from(step))).toList()
          : const [],
      customer: json['customer'] is Map ? Map<String, dynamic>.from(json['customer'] as Map) : const {},
      deliveryAddress: json['delivery_address'] is Map ? Map<String, dynamic>.from(json['delivery_address'] as Map) : const {},
      paymentMethod: json['payment_method']?.toString() ?? 'cash_on_delivery',
      paymentStatus: json['payment_status']?.toString() ?? 'pending',
      notes: json['notes']?.toString(),
      subtotal: _asDouble(json['subtotal']),
      shippingFee: _asDouble(json['shipping_fee']),
      tax: _asDouble(json['tax']),
      discount: _asDouble(json['discount']),
      total: _asDouble(json['total']),
      itemCount: _asInt(json['item_count']),
      placedAt: _asDate(json['placed_at']),
      updatedAt: _asDate(json['updated_at']),
      items: rawItems is List
          ? rawItems.whereType<Map>().map((item) => OrderItemModel.fromJson(Map<String, dynamic>.from(item))).toList()
          : const [],
    );
  }
}

int _asInt(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

double _asDouble(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

DateTime? _asDate(dynamic value) => value == null ? null : DateTime.tryParse(value.toString());
