import '../core/network/api_client.dart';
import '../core/storage/token_storage.dart';
import '../models/delivery_model.dart';
import '../models/delivery_ops_models.dart';

class DeliveryAccountBlockedException implements Exception {
  DeliveryAccountBlockedException({
    required this.message,
    required this.approvalStatus,
  });

  final String message;
  final DeliveryAccountApprovalStatus approvalStatus;

  @override
  String toString() => message;
}

class DeliveryListPage {
  const DeliveryListPage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
  });

  final List<DeliveryModel> items;
  final int currentPage;
  final int lastPage;
  final int total;

  bool get hasMore => currentPage < lastPage;
}

class DeliveryService {
  DeliveryService({ApiClient? client, TokenStorage? storage})
      : _client = client ?? ApiClient(),
        _storage = storage ?? TokenStorage();

  final ApiClient _client;
  final TokenStorage _storage;
  int? _verifiedLocationUserId;
  String? _verifiedLocationToken;

  /// Scope persistent financial intent and GPS to the API environment as well as user.
  String get payoutScopeBaseUrl => _client.baseUrl;
  String get locationScopeBaseUrl => _client.baseUrl;

  /// Only use an identity bound to the still-current session. The backend also
  /// checks expected_user_id, closing the race between this check and upload.
  Future<int?> verifiedLocationUserId() async {
    final token = await _storage.read();
    return token != null && token == _verifiedLocationToken
        ? _verifiedLocationUserId
        : null;
  }

  void _forgetLocationIdentity() {
    _verifiedLocationUserId = null;
    _verifiedLocationToken = null;
  }

  // Laravel returns user and driver as siblings. The model supports a nested
  // driver, so retain both instead of silently discarding the driver record.
  Map<String, dynamic> _profilePayload(Map<String, dynamic> response) {
    final user = response['user'] is Map
        ? Map<String, dynamic>.from(response['user'] as Map)
        : (response['data'] is Map
            ? Map<String, dynamic>.from(response['data'] as Map)
            : <String, dynamic>{});
    if (response['driver'] is Map &&
        user['driver'] == null &&
        user['delivery_driver'] == null) {
      user['driver'] = Map<String, dynamic>.from(response['driver'] as Map);
    }
    return user;
  }

  Future<bool> hasSession() async => (await _storage.read()) != null;

  /// Supports login by email OR phone number (`identifier`) and surfaces
  /// structured 403 account-approval payloads cleanly.
  Future<DeliveryDriverProfile> login(
      String identifier, String password) async {
    _forgetLocationIdentity();
    final trimmed = identifier.trim();
    final payload = <String, dynamic>{
      'identifier': trimmed,
      if (trimmed.contains('@')) 'email': trimmed,
      'password': password,
    };

    try {
      final response = await _client.post('/delivery/login',
          body: payload, authenticated: false);
      final token = response['token']?.toString();
      if (token == null || token.isEmpty) {
        throw const ApiException(
            'تعذر إتمام تسجيل الدخول. تحقق من البيانات وحاول مجددًا.');
      }
      await _storage.save(token);
      return DeliveryDriverProfile.fromJson(_profilePayload(response));
    } on ApiException catch (e) {
      if (e.statusCode == 403 && e.payload != null) {
        throw DeliveryAccountBlockedException(
          message: e.message,
          approvalStatus: DeliveryAccountApprovalStatus.fromJson(e.payload!),
        );
      }
      rethrow;
    }
  }

  /// Registers a new delivery driver with full onboarding metadata and consents.
  Future<DeliveryAccountApprovalStatus> register({
    required String name,
    required String email,
    required String phone,
    required String password,
    String? country,
    String? city,
    String? area,
    String? vehicleType,
    String? vehicleNumber,
    String? vehicleMake,
    String? vehicleModel,
    int? vehicleYear,
    String? vehicleColor,
    required bool acceptTerms,
    required bool acceptPrivacy,
    required bool acceptFieldPolicy,
  }) async {
    final response = await _client.post(
      '/delivery/register',
      authenticated: false,
      body: {
        'name': name.trim(),
        'email': email.trim(),
        'phone': phone.trim(),
        'password': password,
        'password_confirmation': password,
        if (country != null && country.trim().isNotEmpty)
          'country': country.trim(),
        if (city != null && city.trim().isNotEmpty) 'city': city.trim(),
        if (area != null && area.trim().isNotEmpty) 'area': area.trim(),
        if (vehicleType != null && vehicleType.trim().isNotEmpty)
          'vehicle_type': vehicleType.trim(),
        if (vehicleNumber != null && vehicleNumber.trim().isNotEmpty)
          'vehicle_number': vehicleNumber.trim(),
        if (vehicleMake != null && vehicleMake.trim().isNotEmpty)
          'vehicle_make': vehicleMake.trim(),
        if (vehicleModel != null && vehicleModel.trim().isNotEmpty)
          'vehicle_model': vehicleModel.trim(),
        if (vehicleYear != null) 'vehicle_year': vehicleYear,
        if (vehicleColor != null && vehicleColor.trim().isNotEmpty)
          'vehicle_color': vehicleColor.trim(),
        'accept_terms': acceptTerms,
        'accept_privacy': acceptPrivacy,
        'accept_field_policy': acceptFieldPolicy,
      },
    );
    return DeliveryAccountApprovalStatus.fromJson(response);
  }

  Future<void> logout() async {
    _forgetLocationIdentity();
    try {
      await _client.post('/delivery/logout');
    } finally {
      await _storage.clear();
    }
  }

  Future<void> logoutAllDevices() async {
    _forgetLocationIdentity();
    try {
      await _client.post('/delivery/logout-all');
    } finally {
      await _storage.clear();
    }
  }

  Future<DeliveryDriverProfile> me() async {
    final before = await _storage.read();
    final response = await _client.get('/delivery/me');
    final after = await _storage.read();
    if (before == null || before.isEmpty || before != after) {
      _forgetLocationIdentity();
      throw StateError('تغيرت الجلسة أثناء التحقق من حساب المندوب.');
    }
    final profile = DeliveryDriverProfile.fromJson(_profilePayload(response));
    if (profile.id <= 0) {
      _forgetLocationIdentity();
      throw StateError('تعذر التحقق من هوية حساب المندوب.');
    }
    _verifiedLocationUserId = profile.id;
    _verifiedLocationToken = before;
    return profile;
  }

  Future<DeliveryAccountApprovalStatus> accountStatus() async {
    final response = await _client.get('/delivery/status');
    final data = response['data'] is Map
        ? Map<String, dynamic>.from(response['data'] as Map)
        : response;
    return DeliveryAccountApprovalStatus.fromJson(data);
  }

  Future<DeliveryDashboard> dashboard() async {
    final response = await _client.get('/delivery/dashboard');
    return DeliveryDashboard.fromJson(
      Map<String, dynamic>.from((response['data'] as Map?) ?? const {}),
    );
  }

  Future<bool> updateAvailability(bool isAvailable) async {
    final response = await _client
        .put('/delivery/availability', body: {'is_available': isAvailable});
    return (response['data'] as Map?)?['is_available'] == true;
  }

  Future<List<DeliveryModel>> deliveries({
    String? tab,
    String? status,
    String? query,
    String? from,
    String? to,
    String? sort,
    int page = 1,
    int perPage = 20,
  }) async {
    final result = await deliveriesPage(
      tab: tab,
      status: status,
      query: query,
      from: from,
      to: to,
      sort: sort,
      page: page,
      perPage: perPage,
    );
    return result.items;
  }

  Future<DeliveryListPage> deliveriesPage({
    String? tab,
    String? status,
    String? query,
    String? from,
    String? to,
    String? sort,
    int page = 1,
    int perPage = 20,
  }) async {
    final params = <String, String>{
      'page': '$page',
      'per_page': '$perPage',
      if (tab != null && tab.isNotEmpty) 'tab': tab,
      if (status != null && status.isNotEmpty) 'status': status,
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      if (from != null && from.isNotEmpty) 'from': from,
      if (to != null && to.isNotEmpty) 'to': to,
      if (sort != null && sort.isNotEmpty) 'sort': sort,
    };
    final qs = Uri(queryParameters: params).query;
    final response = await _client.get('/delivery/deliveries?$qs');
    final items = (response['data'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => DeliveryModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
    final meta = response['meta'] is Map
        ? Map<String, dynamic>.from(response['meta'] as Map)
        : const <String, dynamic>{};
    return DeliveryListPage(
      items: items,
      currentPage: (meta['current_page'] as num?)?.toInt() ?? page,
      lastPage: (meta['last_page'] as num?)?.toInt() ?? 1,
      total: (meta['total'] as num?)?.toInt() ?? items.length,
    );
  }

  Future<DeliveryModel> delivery(int id) async {
    final response = await _client.get('/delivery/deliveries/$id');
    return DeliveryModel.fromJson(
      Map<String, dynamic>.from((response['data'] as Map?) ?? const {}),
    );
  }

  Future<DeliveryModel> updateStatus(
    int id,
    String status, {
    String? notes,
    String? reason,
    double? latitude,
    double? longitude,
  }) async {
    final response = await _client.put(
      '/delivery/deliveries/$id/status',
      body: {
        'status': status,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
      },
    );
    return DeliveryModel.fromJson(
      Map<String, dynamic>.from((response['data'] as Map?) ?? const {}),
    );
  }

  /// Records the driver's live GPS position against an active delivery.
  /// Strictly matches backend `DeliveryLocationRequest` (`latitude`, `longitude`, `accuracy`, `speed`, `heading`).
  Future<void> updateLocation(
    int id, {
    required double latitude,
    required double longitude,
    double? accuracy,
    double? speed,
    double? heading,
  }) async {
    await _client.put(
      '/delivery/deliveries/$id/location',
      body: {
        'latitude': latitude,
        'longitude': longitude,
        if (accuracy != null && accuracy >= 0) 'accuracy': accuracy,
        if (speed != null && speed >= 0) 'speed': speed,
        if (heading != null && heading >= 0 && heading <= 360)
          'heading': heading,
      },
    );
  }

  /// Flushes offline GPS breadcrumbs with server-side `client_event_id` deduplication.
  Future<Map<String, dynamic>> syncLocations(List<Map<String, dynamic>> points,
      {required int expectedUserId}) async {
    final response = await _client.post('/delivery/sync/locations',
        body: {'points': points, 'expected_user_id': expectedUserId});
    return Map<String, dynamic>.from((response['data'] as Map?) ?? const {});
  }

  Future<DeliveryModel> confirmDelivery(
    int id, {
    required String otp,
    String? recipientName,
    String? notes,
    String? signatureData,
    double? latitude,
    double? longitude,
    List<int>? proofImageBytes,
    String? proofImageName,
  }) async {
    if (proofImageBytes != null &&
        proofImageBytes.isNotEmpty &&
        proofImageName != null) {
      final fields = <String, String>{
        'otp': otp.trim(),
        if (recipientName != null && recipientName.trim().isNotEmpty)
          'recipient_name': recipientName.trim(),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        if (signatureData != null && signatureData.isNotEmpty)
          'signature_data': signatureData,
        if (latitude != null) 'latitude': '$latitude',
        if (longitude != null) 'longitude': '$longitude',
      };
      final response = await _client.postMultipartBytes(
        '/delivery/deliveries/$id/confirm',
        fields: fields,
        fileField: 'proof_image',
        fileBytes: proofImageBytes,
        fileName: proofImageName,
      );
      return DeliveryModel.fromJson(
        Map<String, dynamic>.from((response['data'] as Map?) ?? const {}),
      );
    }

    final response = await _client.post(
      '/delivery/deliveries/$id/confirm',
      body: {
        'otp': otp.trim(),
        if (recipientName != null && recipientName.trim().isNotEmpty)
          'recipient_name': recipientName.trim(),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        if (signatureData != null && signatureData.isNotEmpty)
          'signature_data': signatureData,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
      },
    );
    return DeliveryModel.fromJson(
      Map<String, dynamic>.from((response['data'] as Map?) ?? const {}),
    );
  }

  // --- Password recovery --------------------------------------------------
  Future<String> requestPasswordReset(String email) async {
    final response = await _client.post('/delivery/forgot-password',
        body: {'email': email.trim()}, authenticated: false);
    return (response['message'] ?? 'تم إرسال رمز التحقق إلى بريدك الإلكتروني.')
        .toString();
  }

  Future<void> verifyPasswordResetCode(String email, String code) async {
    await _client.post(
      '/delivery/verify-reset-code',
      authenticated: false,
      body: {'email': email.trim(), 'code': code.trim()},
    );
  }

  Future<void> resetPassword({
    required String email,
    required String code,
    required String password,
  }) async {
    await _client.post(
      '/delivery/reset-password',
      authenticated: false,
      body: {
        'email': email.trim(),
        'code': code.trim(),
        'password': password,
        'password_confirmation': password,
      },
    );
  }

  // --- Profile / vehicle / security / device token -------------------------
  Future<DeliveryDriverProfile> updateProfile({
    String? name,
    String? email,
    String? phone,
    String? city,
    String? area,
    String? currentPassword,
  }) async {
    final body = <String, dynamic>{};
    if (name != null) body['name'] = name.trim();
    if (email != null) body['email'] = email.trim();
    if (phone != null) body['phone'] = phone.trim();
    if (city != null) body['city'] = city.trim();
    if (area != null) body['area'] = area.trim();
    if (currentPassword != null && currentPassword.isNotEmpty) {
      body['current_password'] = currentPassword;
    }
    final response = await _client.put('/delivery/profile', body: body);
    return DeliveryDriverProfile.fromJson(_profilePayload(response));
  }

  Future<void> updateVehicle({
    required String vehicleType,
    required String vehicleNumber,
    String? vehicleMake,
    String? vehicleModel,
    int? vehicleYear,
    String? vehicleColor,
    String? payoutMethod,
    String? payoutAccount,
  }) async {
    await _client.put('/delivery/profile/vehicle', body: {
      'vehicle_type': vehicleType,
      'vehicle_number': vehicleNumber.trim(),
      if (vehicleMake != null && vehicleMake.trim().isNotEmpty)
        'vehicle_make': vehicleMake.trim(),
      if (vehicleModel != null && vehicleModel.trim().isNotEmpty)
        'vehicle_model': vehicleModel.trim(),
      if (vehicleYear != null) 'vehicle_year': vehicleYear,
      if (vehicleColor != null && vehicleColor.trim().isNotEmpty)
        'vehicle_color': vehicleColor.trim(),
      if (payoutMethod != null && payoutMethod.isNotEmpty)
        'payout_method': payoutMethod,
      if (payoutAccount != null && payoutAccount.trim().isNotEmpty)
        'payout_account': payoutAccount.trim(),
    });
  }

  Future<void> changePassword(
      {required String currentPassword,
      required String newPassword,
      String? confirmation}) async {
    await _client.post('/delivery/profile/change-password', body: {
      'current_password': currentPassword,
      'password': newPassword,
      'password_confirmation': confirmation ?? newPassword,
    });
  }

  Future<void> registerDeviceToken({
    required String deviceName,
    required String platform,
    String? fcmToken,
  }) async {
    await _client.post('/delivery/device-token', body: {
      'device_name': deviceName,
      'platform': platform,
      if (fcmToken != null && fcmToken.isNotEmpty) 'fcm_token': fcmToken,
    });
  }

  Future<String> requestAccountClosure(String reason) async {
    final response = await _client.post('/delivery/profile/closure-request',
        body: {'reason': reason.trim()});
    return (response['message'] ?? 'تم تسجيل طلب إغلاق الحساب.').toString();
  }

  // --- Notifications ------------------------------------------------------
  Future<DeliveryNotificationPage> notifications(
      {bool unreadOnly = false, int page = 1}) async {
    final qs = '?page=$page${unreadOnly ? '&unread_only=1' : ''}';
    final response = await _client.get('/delivery/notifications$qs');
    return DeliveryNotificationPage.fromJson(response);
  }

  Future<int> unreadNotificationCount() async {
    final response = await _client.get('/delivery/notifications/unread-count');
    return ((response['data'] as Map?)?['unread'] as num?)?.toInt() ?? 0;
  }

  Future<void> markNotificationRead(int id) async {
    await _client.put('/delivery/notifications/$id/read');
  }

  Future<void> markAllNotificationsRead() async {
    await _client.put('/delivery/notifications/read-all');
  }

  Future<void> deleteNotification(int id) async {
    await _client.delete('/delivery/notifications/$id');
  }

  // --- Shifts -------------------------------------------------------------
  Future<List<DeliveryShiftModel>> shifts({String? status}) async {
    final qs = status != null && status.isNotEmpty ? '?status=$status' : '';
    final response = await _client.get('/delivery/shifts$qs');
    return (response['data'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => DeliveryShiftModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<DeliveryShiftHistory> shiftHistory() async {
    final response = await _client.get('/delivery/shifts/history');
    return DeliveryShiftHistory.fromJson(response);
  }

  Future<DeliveryShiftModel> bookShift(int id) async {
    final response = await _client.post('/delivery/shifts/$id/book');
    return DeliveryShiftModel.fromJson(
        Map<String, dynamic>.from((response['data'] as Map?) ?? const {}));
  }

  Future<void> cancelShiftBooking(int id) async {
    await _client.delete('/delivery/shifts/$id/booking');
  }

  Future<DeliveryShiftModel> startShift(int id) async {
    final response = await _client.post('/delivery/shifts/$id/start');
    return DeliveryShiftModel.fromJson(
        Map<String, dynamic>.from((response['data'] as Map?) ?? const {}));
  }

  Future<DeliveryShiftModel> endShift(int id) async {
    final response = await _client.post('/delivery/shifts/$id/end');
    return DeliveryShiftModel.fromJson(
        Map<String, dynamic>.from((response['data'] as Map?) ?? const {}));
  }

  // --- Earnings, reports, wallet & payouts ---------------------------------
  Future<EarningsSummary> earningsSummary() async {
    final response = await _client.get('/delivery/earnings/summary');
    return EarningsSummary.fromJson(
        Map<String, dynamic>.from((response['data'] as Map?) ?? const {}));
  }

  Future<DeliveryEarningsReport> earningsReport(
      {String period = 'month'}) async {
    final response =
        await _client.get('/delivery/earnings/report?period=$period');
    return DeliveryEarningsReport.fromJson(
        Map<String, dynamic>.from((response['data'] as Map?) ?? const {}));
  }

  Future<List<EarningEntry>> earnings({String? status, int page = 1}) async {
    final qs =
        '?page=$page${status != null && status.isNotEmpty ? '&status=$status' : ''}';
    final response = await _client.get('/delivery/earnings$qs');
    return (response['data'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => EarningEntry.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<List<WalletTransaction>> transactions() async {
    final response = await _client.get('/delivery/earnings/transactions');
    return (response['data'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => WalletTransaction.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<WalletSummary> wallet() async {
    final response = await _client.get('/delivery/wallet');
    return WalletSummary.fromJson(
        Map<String, dynamic>.from((response['data'] as Map?) ?? const {}));
  }

  Future<List<DeliveryPayoutModel>> payouts() async {
    final response = await _client.get('/delivery/payouts');
    return (response['data'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => DeliveryPayoutModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<DeliveryPayoutModel> requestPayout({
    required double amount,
    String? method,
    String? notes,
    required String idempotencyKey,
    required int expectedUserId,
  }) async {
    if (idempotencyKey.trim().isEmpty || expectedUserId <= 0) {
      throw const ApiException('تعذر التحقق من الحساب أو مفتاح طلب التحويل.');
    }
    final response = await _client.post('/delivery/payouts', body: {
      'amount': amount,
      if (method != null && method.isNotEmpty) 'payment_method': method,
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      'idempotency_key': idempotencyKey,
      'client_user_id': expectedUserId,
    });
    final data = response['data'];
    if (response['success'] != true ||
        data is! Map ||
        data['id'] is! num ||
        data['amount'] is! num ||
        data['status'] is! String ||
        data['reference'] is! String ||
        (method != null && data['payment_method'] != method)) {
      throw const ApiException(
          'استجابة التحويل غير مكتملة؛ لم تتأكد نتيجة الطلب.');
    }
    return DeliveryPayoutModel.fromJson(Map<String, dynamic>.from(data));
  }

  // --- Performance, ratings & rewards -------------------------------------
  Future<DeliveryPerformance> performance() async {
    final response = await _client.get('/delivery/performance');
    return DeliveryPerformance.fromJson(
        Map<String, dynamic>.from((response['data'] as Map?) ?? const {}));
  }

  Future<DeliveryRatingsPage> ratings() async {
    final response = await _client.get('/delivery/ratings');
    return DeliveryRatingsPage.fromJson(response);
  }

  Future<DeliveryRewardsSummary> rewards() async {
    final response = await _client.get('/delivery/rewards');
    return DeliveryRewardsSummary.fromJson(
        Map<String, dynamic>.from((response['data'] as Map?) ?? const {}));
  }

  // --- Documents ----------------------------------------------------------
  Future<List<DeliveryDocumentModel>> documents() async {
    final response = await _client.get('/delivery/documents');
    return (response['data'] as List? ?? const [])
        .whereType<Map>()
        .map(
            (e) => DeliveryDocumentModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<DeliveryDocumentModel> uploadDocument({
    required String documentType,
    String? documentNumber,
    String? expiresAt,
    String? filePath,
    List<int>? fileBytes,
    String? fileName,
  }) async {
    final fields = <String, String>{
      'document_type': documentType,
      if (documentNumber != null && documentNumber.trim().isNotEmpty)
        'document_number': documentNumber.trim(),
      if (expiresAt != null && expiresAt.trim().isNotEmpty)
        'expires_at': expiresAt.trim(),
    };

    if (fileBytes != null && fileBytes.isNotEmpty && fileName != null) {
      final response = await _client.postMultipartBytes(
        '/delivery/documents',
        fields: fields,
        fileField: 'file',
        fileBytes: fileBytes,
        fileName: fileName,
      );
      return DeliveryDocumentModel.fromJson(
          Map<String, dynamic>.from((response['data'] as Map?) ?? const {}));
    }

    if (filePath != null && filePath.trim().isNotEmpty) {
      final response = await _client.postMultipart(
        '/delivery/documents',
        fields: fields,
        fileField: 'file',
        filePath: filePath.trim(),
      );
      return DeliveryDocumentModel.fromJson(
          Map<String, dynamic>.from((response['data'] as Map?) ?? const {}));
    }

    final response = await _client.post('/delivery/documents', body: fields);
    return DeliveryDocumentModel.fromJson(
        Map<String, dynamic>.from((response['data'] as Map?) ?? const {}));
  }

  Future<void> deleteDocument(int id) async {
    await _client.delete('/delivery/documents/$id');
  }

  // --- Support ------------------------------------------------------------
  Future<List<DeliveryTicketModel>> tickets({String? status}) async {
    final qs = status != null && status.isNotEmpty ? '?status=$status' : '';
    final response = await _client.get('/delivery/support/tickets$qs');
    return (response['data'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => DeliveryTicketModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<DeliveryTicketModel> ticketDetail(int id) async {
    final response = await _client.get('/delivery/support/tickets/$id');
    return DeliveryTicketModel.fromJson(
      Map<String, dynamic>.from((response['data'] as Map?) ?? const {}),
      withMessages: true,
    );
  }

  Future<DeliveryTicketModel> createTicket({
    required String category,
    required String subject,
    required String description,
    String priority = 'normal',
    int? deliveryId,
  }) async {
    final response = await _client.post('/delivery/support/tickets', body: {
      'category': category,
      'subject': subject.trim(),
      'description': description.trim(),
      'priority': priority,
      if (deliveryId != null) 'delivery_id': deliveryId,
    });
    return DeliveryTicketModel.fromJson(
      Map<String, dynamic>.from((response['data'] as Map?) ?? const {}),
      withMessages: true,
    );
  }

  Future<void> replyTicket(int id, String message) async {
    await _client.post('/delivery/support/tickets/$id/messages',
        body: {'message': message.trim()});
  }

  // --- Safety -------------------------------------------------------------
  Future<List<SafetyIncidentModel>> incidents() async {
    final response = await _client.get('/delivery/safety/incidents');
    return (response['data'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => SafetyIncidentModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> reportIncident({
    required String incidentType,
    required String description,
    String severity = 'high',
    int? deliveryId,
    double? latitude,
    double? longitude,
  }) async {
    await _client.post('/delivery/safety/incidents', body: {
      'incident_type': incidentType,
      'severity': severity,
      'description': description.trim(),
      if (deliveryId != null) 'delivery_id': deliveryId,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
    });
  }

  Future<void> shareLocation({
    required double latitude,
    required double longitude,
    double? accuracy,
    int? deliveryId,
  }) async {
    await _client.post('/delivery/safety/location-share', body: {
      'latitude': latitude,
      'longitude': longitude,
      if (accuracy != null) 'accuracy': accuracy,
      if (deliveryId != null) 'delivery_id': deliveryId,
    });
  }

  // --- Chatbot ------------------------------------------------------------
  Future<List<DeliveryChatMessage>> chatbotHistory() async {
    final response = await _client.get('/delivery/chatbot/history');
    final data =
        Map<String, dynamic>.from((response['data'] as Map?) ?? const {});
    return (data['messages'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => DeliveryChatMessage.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<DeliveryChatMessage> sendChatbotMessage(String message) async {
    final response =
        await _client.post('/delivery/chatbot', body: {'message': message});
    final data =
        Map<String, dynamic>.from((response['data'] as Map?) ?? const {});
    final reply =
        Map<String, dynamic>.from((data['reply'] as Map?) ?? const {});
    return DeliveryChatMessage.fromJson(reply);
  }
}
