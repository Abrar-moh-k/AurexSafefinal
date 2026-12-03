import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/payment_model.dart';
import '../payment_intent.dart';
import '../services/payment_service.dart';

enum PaymentStatus { initial, loading, ready, error }

class PaymentController extends ChangeNotifier {
  PaymentController({PaymentService? service, CustomerPaymentIntentStore? intentStore})
      : _service = service ?? PaymentService() {
    _coordinator = DurableCustomerPaymentCoordinator(
      store: intentStore ?? SecureCustomerPaymentIntentStore(),
      send: (intent) => _service.initiate(
        intent.orderId,
        provider: intent.provider,
        idempotencyKey: intent.key,
        expectedUserId: intent.userId,
        paymentProofUrl: intent.paymentProofUrl,
      ),
    );
  }

  final PaymentService _service;
  late final DurableCustomerPaymentCoordinator _coordinator;
  PaymentStatus status = PaymentStatus.initial;
  PaymentModel? payment;
  String? errorMessage;
  CustomerPaymentIntent? _pending;
  int? _loadedUserId;
  int? _loadedOrderId;
  bool _disposed = false;

  bool get isLoading => status == PaymentStatus.loading;
  bool get hasPendingIntent => _pending != null;
  String? get pendingProvider => _pending?.provider;
  bool get canInitiate => !isLoading && _loadedUserId != null &&
      (hasPendingIntent || (status == PaymentStatus.ready && payment == null));

  String _scope(int userId, int orderId) =>
      DurableCustomerPaymentCoordinator.scopeFor(_service.environment, userId, orderId);

  Future<bool> initiate(
    int orderId, {
    String provider = 'cash_on_delivery',
    String? paymentProofUrl,
  }) async {
    if (!canInitiate || _loadedOrderId != orderId) return false;
    status = PaymentStatus.loading;
    errorMessage = null;
    _notify();
    final originalUserId = _loadedUserId!;
    final scope = _scope(originalUserId, orderId);
    try {
      final currentUserId = await _service.authenticatedCustomerId();
      if (currentUserId != originalUserId) {
        // Do not show or operate on the previous account's payment after a
        // switch; the server checks expected_user_id again at request time.
        _loadedUserId = null;
        _loadedOrderId = null;
        _pending = null;
        payment = null;
        throw StateError('تغيّرت الجلسة؛ أعد تحميل حالة الدفع بالحساب الصحيح.');
      }
      final receipt = hasPendingIntent
          ? await _coordinator.retry(scope, userId: originalUserId, orderId: orderId)
          : await _coordinator.begin(scope,
              userId: originalUserId, orderId: orderId, provider: provider, paymentProofUrl: paymentProofUrl);
      // Avoid displaying one account's receipt after an account switch while
      // the request was in flight. A confirmed server receipt is recoverable
      // through load even if this subsequent identity check fails.
      if (await _service.authenticatedCustomerId() != originalUserId) {
        _loadedUserId = null;
        _loadedOrderId = null;
        _pending = null;
        payment = null;
        throw StateError('تغيّرت الجلسة؛ أعد تحميل حالة الدفع بالحساب الصحيح.');
      }
      payment = receipt;
      _pending = await _coordinator.pending(scope, userId: originalUserId, orderId: orderId);
      status = PaymentStatus.ready;
      _notify();
      return true;
    } catch (error) {
      Object visibleError = error;
      if (_loadedUserId != null) {
        // A timeout, malformed receipt, rejection, or storage error must not
        // silently create a new key. Read the saved intent for an exact retry.
        try {
          _pending = await _coordinator.pending(scope, userId: originalUserId, orderId: orderId);
        } catch (_) {
          _loadedUserId = null;
          _loadedOrderId = null;
          _pending = null;
          payment = null;
          visibleError = StateError('تعذر قراءة مرجع الدفع المحفوظ؛ تواصل مع الدعم.');
        }
      }
      status = PaymentStatus.error;
      errorMessage = _message(visibleError, 'تعذر تأكيد حالة الدفع؛ أعد التحقق أو تواصل مع الدعم.');
      _notify();
      return false;
    }
  }

  Future<void> load(int orderId) async {
    if (isLoading) return;
    status = PaymentStatus.loading;
    errorMessage = null;
    payment = null;
    _pending = null;
    _loadedUserId = null;
    _loadedOrderId = null;
    _notify();
    try {
      final userId = await _service.authenticatedCustomerId();
      final scope = _scope(userId, orderId);
      final pending = await _coordinator.pending(scope, userId: userId, orderId: orderId);
      final loaded = await _service.fetch(orderId, expectedUserId: userId);
      if (loaded != null && (loaded.orderId != orderId || loaded.customerId != userId)) {
        throw StateError('حالة الدفع لا تطابق الحساب أو الطلب؛ تواصل مع الدعم.');
      }
      if (await _service.authenticatedCustomerId() != userId) {
        throw StateError('تغيّرت الجلسة؛ أعد تحميل حالة الدفع بالحساب الصحيح.');
      }
      payment = loaded;
      _pending = pending;
      _loadedUserId = userId;
      _loadedOrderId = orderId;
      status = PaymentStatus.ready;
    } catch (error) {
      status = PaymentStatus.error;
      errorMessage = _message(error, 'تعذر تحميل حالة الدفع.');
    }
    _notify();
  }

  String _message(Object error, String fallback) {
    if (error is ApiException) return error.message;
    if (error is StateError) return error.message.toString();
    if (error is FormatException) return 'تعذر قراءة مرجع الدفع المحفوظ؛ تواصل مع الدعم.';
    return fallback;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
