/// Refund or withdrawal approval request as returned by
/// `/admin/refund-requests` and `/admin/withdrawal-requests`.
class FinanceApprovalItem {
  const FinanceApprovalItem({
    required this.id,
    required this.amount,
    required this.reason,
    required this.status,
    required this.reference,
    required this.makerName,
    required this.checkerName,
    required this.providerReference,
    required this.reviewNote,
    required this.createdAt,
    required this.reviewedAt,
    required this.settledAt,
    required this.isRefund,
    required this.paymentId,
    required this.walletId,
    required this.vendorName,
  });

  final int id;
  final double amount;
  final String reason;
  final String status;
  final String reference;
  final String makerName;
  final String checkerName;
  final String? providerReference;
  final String? reviewNote;
  final DateTime? createdAt;
  final DateTime? reviewedAt;
  final DateTime? settledAt;
  final bool isRefund;
  final int? paymentId;
  final int? walletId;
  final String? vendorName;

  bool get isPending => status == 'pending_approval' || status == 'requested';
  bool get isAwaitingSettlement => status == 'approved_pending_provider';
  bool get isCompleted => status == 'completed';
  bool get isRejected => status == 'rejected';

  factory FinanceApprovalItem.fromJson(Map<String, dynamic> json, {required bool isRefund}) {
    return FinanceApprovalItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      reason: json['reason']?.toString() ?? '',
      status: json['status']?.toString() ?? 'pending_approval',
      reference: isRefund
          ? 'REF-${json['id']}'
          : 'WDR-${json['id']}',
      makerName: json['requester_name']?.toString() ?? '—',
      checkerName: json['reviewer_name']?.toString() ?? '—',
      providerReference: json['provider_reference']?.toString(),
      reviewNote: json['review_note']?.toString(),
      createdAt: _date(json['created_at']),
      reviewedAt: _date(json['reviewed_at']),
      settledAt: _date(json['settled_at']),
      isRefund: isRefund,
      paymentId: (json['payment_id'] as num?)?.toInt(),
      walletId: (json['wallet_id'] as num?)?.toInt(),
      vendorName: json['vendor_name']?.toString(),
    );
  }

  static DateTime? _date(Object? value) =>
      value == null ? null : DateTime.tryParse(value.toString())?.toLocal();
}

class FinanceApprovalQueue {
  const FinanceApprovalQueue({
    required this.items,
    required this.stats,
    required this.lastPage,
    required this.currentPage,
    required this.total,
  });

  final List<FinanceApprovalItem> items;
  final Map<String, int> stats;
  final int lastPage;
  final int currentPage;
  final int total;
}
