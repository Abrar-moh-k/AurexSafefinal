class PaymentModel {
  const PaymentModel({
    required this.id,
    required this.orderId,
    required this.provider,
    required this.amount,
    required this.currency,
    required this.status,
    this.customerId = 0,
    this.idempotencyKey,
    this.requestedProvider,
    this.requiresReconciliation = false,
    this.paidAt,
    this.paymentProofUrl,
    this.verifiedAt,
    this.verificationNote,
  });

  final int id;
  final int orderId;
  final int customerId;
  final String? idempotencyKey;
  final String? requestedProvider;
  final bool requiresReconciliation;
  final String provider;
  final double amount;
  final String currency;
  final String status;
  final DateTime? paidAt;
  final String? paymentProofUrl;
  final DateTime? verifiedAt;
  final String? verificationNote;

  factory PaymentModel.fromJson(Map<String, dynamic> json) {
    return PaymentModel(
      id: _int(json['id']),
      orderId: _int(json['order_id']),
      customerId: _int(json['customer_id']),
      idempotencyKey: json['idempotency_key']?.toString(),
      requestedProvider: json['requested_provider']?.toString(),
      requiresReconciliation: json['requires_reconciliation'] == true,
      provider: json['provider']?.toString() ?? 'cash_on_delivery',
      amount: _double(json['amount']),
      currency: json['currency']?.toString() ?? 'SAR',
      status: json['status']?.toString() ?? 'pending',
      paidAt: _date(json['paid_at']),
      paymentProofUrl: json['payment_proof_url']?.toString(),
      verifiedAt: _date(json['verified_at']),
      verificationNote: json['verification_note']?.toString(),
    );
  }
}

DateTime? _date(dynamic value) => value == null ? null : DateTime.tryParse(value.toString());
int _int(dynamic value) => value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? 0;
double _double(dynamic value) => value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '') ?? 0;
