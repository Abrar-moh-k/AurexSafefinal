import 'dart:typed_data';

import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../models/admin_delivery_ops_models.dart';

/// Client for `AdminDeliveryOpsController`.
///
/// Every method maps to one route under `/admin/delivery/*`; the console never
/// invents an endpoint. Mutations return the fresh payload so the UI shows the
/// server's decision (including forward-only payout transitions) rather than an
/// optimistic guess.
class AdminDeliveryOpsService {
  AdminDeliveryOpsService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));

  final ApiClient _apiClient;

  static const String shiftsPath = '/admin/delivery/shifts';
  static const String documentsPath = '/admin/delivery/documents';
  static const String safetyPath = '/admin/delivery/safety-incidents';
  static const String ticketsPath = '/admin/delivery/support-tickets';
  static const String payoutsPath = '/admin/delivery/payouts';
  static const String rewardsPath = '/admin/delivery/rewards';

  String _query(Map<String, String> params) {
    final clean = <String, String>{
      for (final entry in params.entries)
        if (entry.value.isNotEmpty) entry.key: entry.value,
    };
    return clean.isEmpty ? '' : '?${Uri(queryParameters: clean).query}';
  }

  // ------------------------------------------------------------------ shifts
  Future<List<AdminShiftModel>> shifts({String status = '', String from = ''}) async {
    final query = _query({'status': status, 'from': from});
    final payload = await _apiClient.get('$shiftsPath$query');
    return _list(payload, AdminShiftModel.fromJson);
  }

  Future<List<AdminShiftModel>> createShifts({
    required DateTime startAt,
    required DateTime endAt,
    String zone = '',
    int repeatDays = 1,
  }) async {
    final payload = await _apiClient.post(shiftsPath, body: {
      'start_at': startAt.toUtc().toIso8601String(),
      'end_at': endAt.toUtc().toIso8601String(),
      if (zone.trim().isNotEmpty) 'zone': zone.trim(),
      'repeat_days': repeatDays.clamp(1, 30),
    });
    return _list(payload, AdminShiftModel.fromJson);
  }

  Future<void> deleteShift(int id) async => _apiClient.delete('$shiftsPath/$id');

  // --------------------------------------------------------------- documents
  Future<OpsPage<AdminDocumentModel>> documents({String reviewStatus = '', int? driverId, int page = 1}) async {
    final query = _query({
      'review_status': reviewStatus,
      'driver_id': driverId?.toString() ?? '',
      'page': '$page',
      'per_page': '20',
    });
    final payload = await _apiClient.get('$documentsPath$query');
    return OpsPage.fromJson(payload, AdminDocumentModel.fromJson);
  }

  // Do not send the bearer token directly to an untrusted file_url from the
  // response; construct the protected endpoint from the numeric document ID.
  Future<Uint8List> documentBytes(int id) => _apiClient.getBytes('$documentsPath/$id/download');

  Future<AdminDocumentModel> reviewDocument(int id, {required bool approve, String reason = ''}) async {
    final payload = await _apiClient.put('$documentsPath/$id/review', body: {
      'review_status': approve ? 'approved' : 'rejected',
      if (!approve) 'rejection_reason': reason.trim(),
    });
    return AdminDocumentModel.fromJson(_map(payload['data']));
  }

  // -------------------------------------------------------- safety incidents
  Future<OpsPage<AdminSafetyIncidentModel>> safetyIncidents({String status = '', int page = 1}) async {
    final query = _query({'status': status, 'page': '$page', 'per_page': '20'});
    final payload = await _apiClient.get('$safetyPath$query');
    return OpsPage.fromJson(payload, AdminSafetyIncidentModel.fromJson);
  }

  Future<AdminSafetyIncidentModel> updateIncident(int id, String status) async {
    final payload = await _apiClient.put('$safetyPath/$id', body: {'status': status});
    return AdminSafetyIncidentModel.fromJson(_map(payload['data']));
  }

  // --------------------------------------------------------- support tickets
  Future<OpsPage<AdminSupportTicketModel>> supportTickets({String status = '', int page = 1}) async {
    final query = _query({'status': status, 'page': '$page', 'per_page': '20'});
    final payload = await _apiClient.get('$ticketsPath$query');
    return OpsPage.fromJson(payload, AdminSupportTicketModel.fromJson);
  }

  Future<void> replyToTicket(int id, String message) async {
    await _apiClient.post('$ticketsPath/$id/reply', body: {'message': message.trim()});
  }

  Future<AdminSupportTicketModel> updateTicket(int id, String status) async {
    final payload = await _apiClient.put('$ticketsPath/$id', body: {'status': status});
    return AdminSupportTicketModel.fromJson(_map(payload['data']));
  }

  // ----------------------------------------------------------------- payouts
  Future<OpsPage<AdminPayoutModel>> payouts({String status = '', int page = 1}) async {
    final query = _query({'status': status, 'page': '$page', 'per_page': '20'});
    final payload = await _apiClient.get('$payoutsPath$query');
    return OpsPage.fromJson(payload, AdminPayoutModel.fromJson);
  }

  /// Forward-only transitions are enforced server-side; a rejected transition
  /// surfaces as an [ApiException] message the console shows verbatim.
  Future<AdminPayoutModel> reviewPayout(int id, String status, {String reason = ''}) async {
    final payload = await _apiClient.put('$payoutsPath/$id', body: {
      'status': status,
      if (status == 'rejected') 'failure_reason': reason.trim(),
    });
    return AdminPayoutModel.fromJson(_map(payload['data']));
  }

  // ----------------------------------------------------------------- rewards
  Future<List<AdminRewardModel>> rewards({int? driverId}) async {
    final query = _query({'driver_id': driverId?.toString() ?? ''});
    final payload = await _apiClient.get('$rewardsPath$query');
    return _list(payload, AdminRewardModel.fromJson);
  }

  Future<AdminRewardModel> createReward({
    required int driverId,
    required String title,
    required double amount,
    String type = 'bonus',
    double? target,
  }) async {
    final payload = await _apiClient.post(rewardsPath, body: {
      'delivery_driver_id': driverId,
      'reward_type': type,
      'title': title.trim(),
      'amount': amount,
      if (target != null) 'target': target,
    });
    return AdminRewardModel.fromJson(_map(payload['data']));
  }

  // ------------------------------------------------------------------ helpers
  Map<String, dynamic> _map(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  List<T> _list<T>(Map<String, dynamic> payload, T Function(Map<String, dynamic>) parse) {
    final raw = payload['data'];
    return raw is List ? raw.whereType<Map>().map((item) => parse(Map<String, dynamic>.from(item))).toList() : <T>[];
  }
}

/// Convenience guard so the console can tell "permission denied" apart from a
/// network failure without string matching on every screen.
bool isPermissionError(Object error) => error is ApiException && error.statusCode == 403;
