import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../models/payment_model.dart';

class PaymentService {
  PaymentService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  String get environment => _apiClient.baseUrl.replaceFirst(RegExp(r'/+$'), '');

  /// Resolve the authenticated server identity rather than trusting a cached
  /// user id. The mutation also includes this id as a session-switch guard.
  Future<int> authenticatedCustomerId() async {
    final payload = await _apiClient.get(AppConstants.customerAuthCheckPath);
    final rawUser = payload['user'];
    if (payload['authenticated'] != true || rawUser is! Map || rawUser['role'] != 'customer') {
      throw const ApiException(message: 'تعذر التحقق من حساب العميل؛ أعد تسجيل الدخول.');
    }
    final id = int.tryParse('${rawUser['id']}');
    if (id == null || id <= 0) {
      throw const ApiException(message: 'تعذر التحقق من هوية العميل.');
    }
    return id;
  }

  Future<PaymentModel> initiate(
    int orderId, {
    required String idempotencyKey,
    required int expectedUserId,
    String provider = 'cash_on_delivery',
    String? paymentProofUrl,
  }) async {
    final payload = await _apiClient.post(
      '${AppConstants.customerPaymentsPath}/$orderId/payments/intent',
      body: {
        'provider': provider,
        'idempotency_key': idempotencyKey,
        'expected_user_id': expectedUserId,
        if (paymentProofUrl != null) 'payment_proof_url': paymentProofUrl,
      },
    );
    if (payload['success'] != true || payload['data'] is! Map) {
      throw const ApiException(message: 'استجابة الدفع غير مكتملة؛ راجع الحالة قبل إعادة المحاولة.');
    }
    return _parsePayment(Map<String, dynamic>.from(payload['data'] as Map));
  }

  Future<PaymentModel?> fetch(int orderId, {required int expectedUserId}) async {
    final payload = await _apiClient.get(
      '${AppConstants.customerPaymentsPath}/$orderId/payment?expected_user_id=$expectedUserId',
    );
    if (payload['success'] != true || !payload.containsKey('data')) {
      throw const ApiException(message: 'استجابة حالة الدفع غير مكتملة.');
    }
    final data = payload['data'];
    if (data == null) return null;
    if (data is! Map) throw const ApiException(message: 'استجابة حالة الدفع غير صالحة.');
    return _parsePayment(Map<String, dynamic>.from(data));
  }

  PaymentModel _parsePayment(Map<String, dynamic> data) {
    final id = int.tryParse('${data['id']}');
    final orderId = int.tryParse('${data['order_id']}');
    final customerId = int.tryParse('${data['customer_id']}');
    final amount = double.tryParse('${data['amount']}');
    bool nonEmptyString(Object? value) => value is String && value.trim().isNotEmpty;
    if (id == null || id <= 0 || orderId == null || orderId <= 0 || customerId == null || customerId <= 0 ||
        amount == null || !amount.isFinite || amount < 0 ||
        !nonEmptyString(data['provider']) || !nonEmptyString(data['requested_provider']) ||
        !nonEmptyString(data['idempotency_key']) || !nonEmptyString(data['currency']) ||
        data['requires_reconciliation'] is! bool ||
        !const {'initiated', 'pending', 'paid', 'failed', 'cancelled', 'refunded'}.contains(data['status']) ||
        !data.containsKey('payment_proof_url') ||
        (data['payment_proof_url'] != null && data['payment_proof_url'] is! String)) {
      throw const ApiException(message: 'إيصال الدفع غير مكتمل؛ تواصل مع الدعم قبل بدء عملية أخرى.');
    }
    return PaymentModel.fromJson(data);
  }
}
