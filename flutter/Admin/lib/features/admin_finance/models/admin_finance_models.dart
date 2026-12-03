class AdminPaymentItem {
  const AdminPaymentItem({required this.id, required this.orderId, required this.orderNumber, required this.customerName, required this.customerEmail, required this.vendorNames, required this.provider, required this.amount, required this.currency, required this.status, required this.statusLabel, required this.failureCode, required this.paidAt, required this.createdAt, required this.orderStatus, this.paymentProofUrl, this.verifiedAt, this.verificationNote});
  final int id, orderId;
  final String orderNumber, customerName, customerEmail, provider, currency, status, statusLabel, failureCode, orderStatus;
  final List<String> vendorNames;
  final double amount;
  final DateTime? paidAt, createdAt, verifiedAt;
  final String? paymentProofUrl, verificationNote;
  factory AdminPaymentItem.fromJson(Map<String, dynamic> json) { final customer = json['customer'] is Map ? Map<String, dynamic>.from(json['customer']) : <String, dynamic>{}; final vendors = json['vendor_names'] is List ? (json['vendor_names'] as List).map((item) => item.toString()).toList() : <String>[]; return AdminPaymentItem(id: _intFinance(json['id']), orderId: _intFinance(json['order_id']), orderNumber: _strFinance(json['order_number']), customerName: _strFinance(customer['name']), customerEmail: _strFinance(customer['email']), vendorNames: vendors, provider: _strFinance(json['provider']), amount: _doubleFinance(json['amount']), currency: _strFinance(json['currency'], 'SAR'), status: _strFinance(json['status']), statusLabel: _strFinance(json['status_label']), failureCode: _strFinance(json['failure_code']), paidAt: _dateFinance(json['paid_at']), createdAt: _dateFinance(json['created_at']), orderStatus: _strFinance(json['order_status']), paymentProofUrl: json['payment_proof_url']?.toString(), verifiedAt: _dateFinance(json['verified_at']), verificationNote: json['verification_note']?.toString()); }
}

class AdminPaymentsPage {
  const AdminPaymentsPage({required this.items, required this.meta, required this.stats});
  final List<AdminPaymentItem> items;
  final AdminFinancePagination meta;
  final AdminPaymentStats stats;
  factory AdminPaymentsPage.fromJson(Map<String, dynamic> json) => AdminPaymentsPage(items: _listFinance(json['data'], AdminPaymentItem.fromJson), meta: AdminFinancePagination.fromJson(json['meta']), stats: AdminPaymentStats.fromJson(json['stats']));
}

class AdminFinancePagination { const AdminFinancePagination({required this.currentPage, required this.lastPage, required this.total}); final int currentPage, lastPage, total; factory AdminFinancePagination.fromJson(dynamic json) { final map = _mapFinance(json); return AdminFinancePagination(currentPage: _intFinance(map['current_page'], 1), lastPage: _intFinance(map['last_page'], 1), total: _intFinance(map['total'])); } }
class AdminPaymentStats { const AdminPaymentStats({required this.total, required this.paid, required this.pending, required this.failed, required this.refunded, required this.paidAmount, required this.failedAmount}); final int total, paid, pending, failed, refunded; final double paidAmount, failedAmount; factory AdminPaymentStats.fromJson(dynamic json) { final map = _mapFinance(json); return AdminPaymentStats(total: _intFinance(map['total']), paid: _intFinance(map['paid']), pending: _intFinance(map['pending']), failed: _intFinance(map['failed']), refunded: _intFinance(map['refunded']), paidAmount: _doubleFinance(map['paid_amount']), failedAmount: _doubleFinance(map['failed_amount'])); } }
String _strFinance(dynamic value, [String fallback = '']) => value == null || value.toString().isEmpty ? fallback : value.toString();
int _intFinance(dynamic value, [int fallback = 0]) => value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? fallback;
double _doubleFinance(dynamic value) => value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '') ?? 0;
DateTime? _dateFinance(dynamic value) => value == null ? null : DateTime.tryParse(value.toString());
Map<String, dynamic> _mapFinance(dynamic value) => value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
List<T> _listFinance<T>(dynamic value, T Function(Map<String, dynamic>) parser) => value is List ? value.whereType<Map>().map((item) => parser(Map<String, dynamic>.from(item))).toList() : <T>[];

class AdminCommissionRuleItem {
  const AdminCommissionRuleItem({required this.id, required this.name, required this.scopeType, required this.productRate, required this.serviceRate, required this.status});
  final int id; final String name, scopeType, status; final double productRate, serviceRate;
  factory AdminCommissionRuleItem.fromJson(Map<String, dynamic> json) => AdminCommissionRuleItem(id: _intFinance(json['id']), name: _strFinance(json['name']), scopeType: _strFinance(json['scope_type']), productRate: _doubleFinance(json['product_rate']), serviceRate: _doubleFinance(json['service_rate']), status: _strFinance(json['status']));
}
class AdminCommissionEntryItem {
  const AdminCommissionEntryItem({required this.id, required this.vendorName, required this.grossAmount, required this.platformAmount, required this.vendorAmount, required this.status});
  final int id; final String vendorName, status; final double grossAmount, platformAmount, vendorAmount;
  factory AdminCommissionEntryItem.fromJson(Map<String, dynamic> json) { final vendor = _mapFinance(json['vendor']); return AdminCommissionEntryItem(id: _intFinance(json['id']), vendorName: _strFinance(vendor['store_name']), grossAmount: _doubleFinance(json['gross_amount']), platformAmount: _doubleFinance(json['platform_amount']), vendorAmount: _doubleFinance(json['vendor_amount']), status: _strFinance(json['status'])); }
}
class AdminWalletItem {
  const AdminWalletItem({required this.id, required this.vendorName, required this.balance, required this.pendingBalance, required this.lifetimeEarnings, required this.totalWithdrawn, required this.currency, required this.status});
  final int id; final String vendorName, currency, status; final double balance, pendingBalance, lifetimeEarnings, totalWithdrawn;
  factory AdminWalletItem.fromJson(Map<String, dynamic> json) { final vendor = _mapFinance(json['vendor']); return AdminWalletItem(id: _intFinance(json['id']), vendorName: _strFinance(vendor['store_name']), balance: _doubleFinance(json['balance']), pendingBalance: _doubleFinance(json['pending_balance']), lifetimeEarnings: _doubleFinance(json['lifetime_earnings']), totalWithdrawn: _doubleFinance(json['total_withdrawn']), currency: _strFinance(json['currency'], 'SAR'), status: _strFinance(json['status'])); }
}
class AdminDisputeItem {
  const AdminDisputeItem({required this.id, required this.caseNumber, required this.customerName, required this.vendorName, required this.priority, required this.status, required this.refundAmount, required this.resolution});
  final int id; final String caseNumber, customerName, vendorName, priority, status, resolution; final double refundAmount;
  factory AdminDisputeItem.fromJson(Map<String, dynamic> json) { final customer = _mapFinance(json['customer']); final vendor = _mapFinance(json['vendor']); return AdminDisputeItem(id: _intFinance(json['id']), caseNumber: _strFinance(json['case_number']), customerName: _strFinance(customer['name']), vendorName: _strFinance(vendor['store_name']), priority: _strFinance(json['priority']), status: _strFinance(json['status']), refundAmount: _doubleFinance(json['refund_amount']), resolution: _strFinance(json['resolution'])); }
}
