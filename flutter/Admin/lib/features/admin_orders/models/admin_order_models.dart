class AdminOrdersPagination {
  const AdminOrdersPagination({required this.currentPage, required this.lastPage, required this.perPage, required this.total});
  final int currentPage, lastPage, perPage, total;
  factory AdminOrdersPagination.fromJson(dynamic value) {
    final json = _mapOrder(value);
    return AdminOrdersPagination(currentPage: _intOrder(json['current_page'], 1), lastPage: _intOrder(json['last_page'], 1), perPage: _intOrder(json['per_page'], 15), total: _intOrder(json['total']));
  }
}

class AdminOrderStats {
  const AdminOrderStats({required this.total, required this.pending, required this.accepted, required this.processing, required this.shipped, required this.delivered, required this.cancelled, required this.revenue});
  final int total, pending, accepted, processing, shipped, delivered, cancelled;
  final double revenue;
  factory AdminOrderStats.fromJson(dynamic value) {
    final json = _mapOrder(value);
    return AdminOrderStats(total: _intOrder(json['total']), pending: _intOrder(json['pending']), accepted: _intOrder(json['accepted']), processing: _intOrder(json['processing']), shipped: _intOrder(json['shipped']), delivered: _intOrder(json['delivered']), cancelled: _intOrder(json['cancelled']), revenue: _doubleOrder(json['revenue']));
  }
}

class AdminOrderItem {
  const AdminOrderItem({required this.id, required this.productName, required this.quantity, required this.unitPrice, required this.lineTotal, required this.imageUrl, required this.vendorName});
  final int id, quantity;
  final String productName, imageUrl, vendorName;
  final double unitPrice, lineTotal;
  factory AdminOrderItem.fromJson(Map<String, dynamic> json) {
    return AdminOrderItem(id: _intOrder(json['id']), productName: _strOrder(json['product_name']), quantity: _intOrder(json['quantity']), unitPrice: _doubleOrder(json['unit_price']), lineTotal: _doubleOrder(json['line_total']), imageUrl: _strOrder(json['image_url']), vendorName: _strOrder(_mapOrder(json['vendor'])['name']));
  }
}

class AdminOrder {
  const AdminOrder({required this.id, required this.orderNumber, required this.status, required this.statusLabel, required this.paymentMethodLabel, required this.paymentStatusLabel, required this.customerName, required this.customerPhone, required this.total, required this.itemCount, required this.placedAt, required this.updatedAt, required this.vendorNames, required this.items, required this.extra});
  final int id, itemCount;
  final String orderNumber, status, statusLabel, paymentMethodLabel, paymentStatusLabel, customerName, customerPhone;
  final double total;
  final DateTime? placedAt, updatedAt;
  final List<String> vendorNames;
  final List<AdminOrderItem> items;
  final Map<String, dynamic> extra;
  factory AdminOrder.fromJson(Map<String, dynamic> json) {
    final customer = _mapOrder(json['customer']);
    final vendors = json['vendors'] is List ? (json['vendors'] as List).whereType<Map>().map((value) => _strOrder(_mapOrder(value)['name'])).where((value) => value.isNotEmpty).toList() : <String>[];
    return AdminOrder(id: _intOrder(json['id']), orderNumber: _strOrder(json['order_number']), status: _strOrder(json['status']), statusLabel: _strOrder(json['status_label']), paymentMethodLabel: _strOrder(json['payment_method_label']), paymentStatusLabel: _strOrder(json['payment_status_label']), customerName: _strOrder(customer['name'], 'عميل غير معروف'), customerPhone: _strOrder(customer['phone']), total: _doubleOrder(json['total']), itemCount: _intOrder(json['item_count']), placedAt: _dateOrder(json['placed_at']), updatedAt: _dateOrder(json['updated_at']), vendorNames: vendors, items: _listOrder(json['items'], AdminOrderItem.fromJson), extra: json);
  }
}

class AdminOrdersPage {
  const AdminOrdersPage({required this.items, required this.meta, required this.stats});
  final List<AdminOrder> items;
  final AdminOrdersPagination meta;
  final AdminOrderStats stats;
  factory AdminOrdersPage.fromJson(Map<String, dynamic> json) => AdminOrdersPage(items: _listOrder(json['data'], AdminOrder.fromJson), meta: AdminOrdersPagination.fromJson(json['meta']), stats: AdminOrderStats.fromJson(json['stats']));
}

class AdminServiceRequestStats {
  const AdminServiceRequestStats({required this.total, required this.pending, required this.accepted, required this.inProgress, required this.awaitingConfirmation, required this.completed, required this.cancelled});
  final int total, pending, accepted, inProgress, awaitingConfirmation, completed, cancelled;
  factory AdminServiceRequestStats.fromJson(dynamic value) {
    final json = _mapOrder(value);
    return AdminServiceRequestStats(total: _intOrder(json['total']), pending: _intOrder(json['pending']), accepted: _intOrder(json['accepted']), inProgress: _intOrder(json['in_progress']), awaitingConfirmation: _intOrder(json['awaiting_confirmation']), completed: _intOrder(json['completed']), cancelled: _intOrder(json['cancelled']));
  }
}

class AdminServiceRequest {
  const AdminServiceRequest({required this.id, required this.requestNumber, required this.status, required this.statusLabel, required this.customerName, required this.customerPhone, required this.vendorName, required this.serviceName, required this.requestDetails, required this.requestDate, required this.scheduledDate, required this.updatedAt, required this.extra});
  final int id;
  final String requestNumber, status, statusLabel, customerName, customerPhone, vendorName, serviceName, requestDetails;
  final DateTime? requestDate, scheduledDate, updatedAt;
  final Map<String, dynamic> extra;
  factory AdminServiceRequest.fromJson(Map<String, dynamic> json) {
    final customer = _mapOrder(json['customer']);
    final vendor = _mapOrder(json['vendor']);
    final service = _mapOrder(json['service']);
    return AdminServiceRequest(id: _intOrder(json['id']), requestNumber: _strOrder(json['request_number']), status: _strOrder(json['request_status']), statusLabel: _strOrder(json['status_label']), customerName: _strOrder(customer['name'], 'عميل غير معروف'), customerPhone: _strOrder(customer['phone']), vendorName: _strOrder(vendor['name'], 'بدون تاجر'), serviceName: _strOrder(service['name'], 'خدمة غير معروفة'), requestDetails: _strOrder(json['request_details']), requestDate: _dateOrder(json['request_date']), scheduledDate: _dateOrder(json['scheduled_date']), updatedAt: _dateOrder(json['updated_at']), extra: json);
  }
}

class AdminServiceRequestsPage {
  const AdminServiceRequestsPage({required this.items, required this.meta, required this.stats});
  final List<AdminServiceRequest> items;
  final AdminOrdersPagination meta;
  final AdminServiceRequestStats stats;
  factory AdminServiceRequestsPage.fromJson(Map<String, dynamic> json) => AdminServiceRequestsPage(items: _listOrder(json['data'], AdminServiceRequest.fromJson), meta: AdminOrdersPagination.fromJson(json['meta']), stats: AdminServiceRequestStats.fromJson(json['stats']));
}

String _strOrder(dynamic value, [String fallback = '']) => value == null || value.toString().isEmpty ? fallback : value.toString();
int _intOrder(dynamic value, [int fallback = 0]) => value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? fallback;
double _doubleOrder(dynamic value) => value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '') ?? 0;
DateTime? _dateOrder(dynamic value) => value == null ? null : DateTime.tryParse(value.toString());
Map<String, dynamic> _mapOrder(dynamic value) => value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
List<T> _listOrder<T>(dynamic value, T Function(Map<String, dynamic>) parser) => value is List ? value.whereType<Map>().map((item) => parser(Map<String, dynamic>.from(item))).toList() : <T>[];
