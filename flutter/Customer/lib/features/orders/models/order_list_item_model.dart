class OrderListItemModel {
  const OrderListItemModel({required this.id, required this.orderNumber, required this.status, required this.statusLabel, required this.total, required this.itemCount, required this.paymentStatus, this.placedAt});
  final int id;
  final String orderNumber;
  final String status;
  final String statusLabel;
  final double total;
  final int itemCount;
  final String paymentStatus;
  final DateTime? placedAt;

  factory OrderListItemModel.fromJson(Map<String, dynamic> json) => OrderListItemModel(id: _int(json['id']), orderNumber: json['order_number']?.toString() ?? '', status: json['status']?.toString() ?? 'pending', statusLabel: json['status_label']?.toString() ?? 'قيد المراجعة', total: _double(json['total']), itemCount: _int(json['item_count']), paymentStatus: json['payment_status']?.toString() ?? 'pending', placedAt: json['placed_at'] == null ? null : DateTime.tryParse(json['placed_at'].toString()));
}

int _int(dynamic value) => value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? 0;
double _double(dynamic value) => value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '') ?? 0;
