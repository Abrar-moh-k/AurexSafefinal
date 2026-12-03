import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../models/finance_approval_models.dart';

/// Finance approval workflow client (maker / checker / settlement).
///
/// The backend rejects self-approval and premature settlement; this client only
/// shapes the calls and keeps the UI in sync with the real state machine.
class FinanceApprovalService {
  FinanceApprovalService({ApiClient? apiClient})
      : _apiClient = apiClient ??
            ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));

  final ApiClient _apiClient;

  Future<FinanceApprovalQueue> queue({required bool refund, String? status, int page = 1}) async {
    final String path = refund ? '/admin/refund-requests' : '/admin/withdrawal-requests';
    final Map<String, String> query = <String, String>{
      'page': '$page',
      'per_page': '20',
      if (status != null && status.isNotEmpty) 'status': status,
    };
    final Map<String, dynamic> payload =
        await _apiClient.get('$path?${Uri(queryParameters: query).query}');
    final Object? meta = payload['meta'];
    final Map<String, dynamic> metaMap = meta is Map<String, dynamic> ? meta : <String, dynamic>{};
    final Map<String, int> stats = <String, int>{};
    final Object? rawStats = payload['stats'];
    if (rawStats is Map<String, dynamic>) {
      rawStats.forEach((String key, Object? value) {
        if (value is num) stats[key] = value.toInt();
      });
    }
    final Object? data = payload['data'];
    return FinanceApprovalQueue(
      items: (data is List<dynamic> ? data : const <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map((Map<String, dynamic> item) => FinanceApprovalItem.fromJson(item, isRefund: refund))
          .toList(growable: false),
      stats: stats,
      currentPage: (metaMap['current_page'] as num?)?.toInt() ?? 1,
      lastPage: (metaMap['last_page'] as num?)?.toInt() ?? 1,
      total: (metaMap['total'] as num?)?.toInt() ?? 0,
    );
  }

  Future<void> decide({
    required bool refund,
    required int id,
    required String status,
    required String note,
  }) async {
    final String path = refund ? '/admin/refund-requests' : '/admin/withdrawal-requests';
    await _apiClient.put('$path/$id/review', body: <String, dynamic>{
      'status': status,
      'review_note': note,
    });
  }

  Future<void> settle({
    required bool refund,
    required int id,
    required String providerReference,
  }) async {
    final String path = refund ? '/admin/refund-requests' : '/admin/withdrawal-requests';
    await _apiClient.post('$path/$id/settle', body: <String, dynamic>{
      'provider_reference': providerReference,
    });
  }

  /// Creates a refund request against a paid payment (maker step).
  Future<void> requestRefund({
    required int paymentId,
    required double amount,
    required String reason,
    required String idempotencyKey,
  }) async {
    await _apiClient.post(
      '/admin/payments/$paymentId/refund-requests',
      body: <String, dynamic>{
        'amount': amount,
        'reason': reason,
        'idempotency_key': idempotencyKey,
      },
    );
  }

  /// Creates a withdrawal request against a vendor wallet (maker step).
  Future<void> requestWithdrawal({
    required int walletId,
    required double amount,
    required String reason,
    required String idempotencyKey,
  }) async {
    await _apiClient.post(
      '/admin/wallets/$walletId/withdrawal-requests',
      body: <String, dynamic>{
        'amount': amount,
        'reason': reason,
        'idempotency_key': idempotencyKey,
      },
    );
  }
}
