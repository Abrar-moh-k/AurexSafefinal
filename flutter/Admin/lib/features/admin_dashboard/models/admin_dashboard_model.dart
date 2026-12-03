class AdminDashboardModel {
  const AdminDashboardModel({required this.period, required this.dateFrom, required this.dateTo, required this.generatedAt, required this.stats, required this.kpis, required this.pendingActions, required this.riskAlerts, required this.ordersOverview, required this.serviceRequestsOverview, required this.trends, required this.recentActivities, required this.recentOrders, required this.recentComplaints});
  final String period, dateFrom, dateTo;
  final DateTime? generatedAt;
  final DashboardStats stats;
  final DashboardKpis kpis;
  final DashboardPendingActions pendingActions;
  final List<DashboardRiskAlert> riskAlerts;
  final List<DashboardStatusItem> ordersOverview, serviceRequestsOverview;
  final DashboardTrends trends;
  final List<DashboardActivity> recentActivities;
  final List<DashboardRecentOrder> recentOrders;
  final List<DashboardRecentComplaint> recentComplaints;

  factory AdminDashboardModel.fromJson(Map<String, dynamic> json) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) parser) => (json[key] is List ? (json[key] as List) : const []).whereType<Map>().map((item) => parser(Map<String, dynamic>.from(item))).toList();
    return AdminDashboardModel(
      period: json['period']?.toString() ?? 'month',
      dateFrom: json['date_from']?.toString() ?? '',
      dateTo: json['date_to']?.toString() ?? '',
      generatedAt: DateTime.tryParse(json['generated_at']?.toString() ?? ''),
      stats: DashboardStats.fromJson(_map(json['stats'])),
      kpis: DashboardKpis.fromJson(_map(json['kpis'])),
      pendingActions: DashboardPendingActions.fromJson(_map(json['pending_actions'])),
      riskAlerts: list('risk_alerts', DashboardRiskAlert.fromJson),
      ordersOverview: list('orders_overview', DashboardStatusItem.fromJson),
      serviceRequestsOverview: list('service_requests_overview', DashboardStatusItem.fromJson),
      trends: DashboardTrends.fromJson(_map(json['trends'])),
      recentActivities: list('recent_activities', DashboardActivity.fromJson),
      recentOrders: list('recent_orders', DashboardRecentOrder.fromJson),
      recentComplaints: list('recent_complaints', DashboardRecentComplaint.fromJson),
    );
  }
}

class DashboardKpis {
  const DashboardKpis({required this.operations, required this.finance});
  final DashboardOperationsKpis operations;
  final DashboardFinanceKpis finance;
  factory DashboardKpis.fromJson(Map<String, dynamic> json) => DashboardKpis(operations: DashboardOperationsKpis.fromJson(_map(json['operations'])), finance: DashboardFinanceKpis.fromJson(_map(json['finance'])));
}

class DashboardOperationsKpis {
  const DashboardOperationsKpis({required this.newUsers, required this.newOrders, required this.completedOrders, required this.cancelledOrders, required this.newServiceRequests, required this.openComplaints});
  final int newUsers, newOrders, completedOrders, cancelledOrders, newServiceRequests, openComplaints;
  factory DashboardOperationsKpis.fromJson(Map<String, dynamic> json) => DashboardOperationsKpis(newUsers: _int(json['new_users']), newOrders: _int(json['new_orders']), completedOrders: _int(json['completed_orders']), cancelledOrders: _int(json['cancelled_orders']), newServiceRequests: _int(json['new_service_requests']), openComplaints: _int(json['open_complaints']));
}

class DashboardFinanceKpis {
  const DashboardFinanceKpis({required this.paidSales, required this.paidTransactions, required this.failedTransactions});
  final double paidSales;
  final int paidTransactions, failedTransactions;
  factory DashboardFinanceKpis.fromJson(Map<String, dynamic> json) => DashboardFinanceKpis(paidSales: _double(json['paid_sales']), paidTransactions: _int(json['paid_transactions']), failedTransactions: _int(json['failed_transactions']));
}

class DashboardRiskAlert {
  const DashboardRiskAlert({required this.key, required this.label, required this.total, required this.severity, required this.routeIndex});
  final String key, label, severity;
  final int total;
  final int? routeIndex;
  factory DashboardRiskAlert.fromJson(Map<String, dynamic> json) => DashboardRiskAlert(key: json['key']?.toString() ?? '', label: json['label']?.toString() ?? '', total: _int(json['total']), severity: json['severity']?.toString() ?? 'medium', routeIndex: json['route_index'] == null ? null : _int(json['route_index']));
}

class DashboardTrends {
  const DashboardTrends({required this.orders, required this.sales, required this.complaints});
  final List<DashboardTrendPoint> orders, sales, complaints;
  factory DashboardTrends.fromJson(Map<String, dynamic> json) => DashboardTrends(orders: _trendList(json['orders']), sales: _trendList(json['sales']), complaints: _trendList(json['complaints']));
}

class DashboardTrendPoint {
  const DashboardTrendPoint({required this.date, required this.total});
  final String date;
  final double total;
  factory DashboardTrendPoint.fromJson(Map<String, dynamic> json) => DashboardTrendPoint(date: json['date']?.toString() ?? '', total: _double(json['total']));
}

class DashboardStats {
  const DashboardStats({required this.users, required this.customers, required this.vendors, required this.categories, required this.products, required this.productsPending, required this.services, required this.servicesPending, required this.orders, required this.serviceRequests, required this.complaintsOpen});
  final int users, customers, vendors, categories, products, productsPending, services, servicesPending, orders, serviceRequests, complaintsOpen;
  factory DashboardStats.fromJson(Map<String, dynamic> json) => DashboardStats(users: _int(json['users']), customers: _int(json['customers']), vendors: _int(json['vendors']), categories: _int(json['categories']), products: _int(json['products']), productsPending: _int(json['products_pending']), services: _int(json['services']), servicesPending: _int(json['services_pending']), orders: _int(json['orders']), serviceRequests: _int(json['service_requests']), complaintsOpen: _int(json['complaints_open']));
}

class DashboardPendingActions {
  const DashboardPendingActions({required this.vendorsPending, required this.productsPending, required this.servicesPending, required this.complaintsOpen, required this.ordersNew, required this.paymentsPending});
  final int vendorsPending, productsPending, servicesPending, complaintsOpen, ordersNew, paymentsPending;
  factory DashboardPendingActions.fromJson(Map<String, dynamic> json) => DashboardPendingActions(vendorsPending: _int(json['vendors_pending']), productsPending: _int(json['products_pending']), servicesPending: _int(json['services_pending']), complaintsOpen: _int(json['complaints_open']), ordersNew: _int(json['orders_new']), paymentsPending: _int(json['payments_pending']));
}

class DashboardStatusItem {
  const DashboardStatusItem({required this.status, required this.statusLabel, required this.total});
  final String status, statusLabel;
  final int total;
  factory DashboardStatusItem.fromJson(Map<String, dynamic> json) => DashboardStatusItem(status: json['status']?.toString() ?? '', statusLabel: json['status_label']?.toString() ?? json['status']?.toString() ?? '', total: _int(json['total']));
}

class DashboardActivity {
  const DashboardActivity({required this.id, required this.action, required this.description, required this.userName, required this.createdAt});
  final int id;
  final String action, description, userName;
  final DateTime? createdAt;
  factory DashboardActivity.fromJson(Map<String, dynamic> json) => DashboardActivity(id: _int(json['id']), action: json['action']?.toString() ?? '', description: json['description']?.toString() ?? '', userName: json['user_name']?.toString() ?? '', createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''));
}

class DashboardRecentOrder {
  const DashboardRecentOrder({required this.id, required this.orderNumber, required this.customerName, required this.total, required this.currency, required this.status, required this.statusLabel, required this.createdAt});
  final int id;
  final String orderNumber, customerName, currency, status, statusLabel;
  final double total;
  final DateTime? createdAt;
  factory DashboardRecentOrder.fromJson(Map<String, dynamic> json) => DashboardRecentOrder(id: _int(json['id']), orderNumber: json['order_number']?.toString() ?? '', customerName: json['customer_name']?.toString() ?? '', total: _double(json['total']), currency: json['currency']?.toString() ?? 'SAR', status: json['status']?.toString() ?? '', statusLabel: json['status_label']?.toString() ?? '', createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''));
}

class DashboardRecentComplaint {
  const DashboardRecentComplaint({required this.id, required this.ticketNumber, required this.title, required this.status, required this.customerName, required this.vendorName, required this.createdAt});
  final int id;
  final String ticketNumber, title, status, customerName, vendorName;
  final DateTime? createdAt;
  factory DashboardRecentComplaint.fromJson(Map<String, dynamic> json) => DashboardRecentComplaint(id: _int(json['id']), ticketNumber: json['ticket_number']?.toString() ?? '', title: json['title']?.toString() ?? '', status: json['status']?.toString() ?? '', customerName: json['customer_name']?.toString() ?? '', vendorName: json['vendor_name']?.toString() ?? '', createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''));
}

List<DashboardTrendPoint> _trendList(dynamic value) => value is List ? value.whereType<Map>().map((item) => DashboardTrendPoint.fromJson(Map<String, dynamic>.from(item))).toList() : <DashboardTrendPoint>[];
Map<String, dynamic> _map(dynamic value) => value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
int _int(dynamic value) => value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? 0;
double _double(dynamic value) => value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '') ?? 0;
