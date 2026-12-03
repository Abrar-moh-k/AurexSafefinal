import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../models/delivery_ops_models.dart';

/// A request whose outcome may be unknown. Amount and method must never change
/// when replaying its idempotency key.
class PayoutIntent {
  const PayoutIntent(
      {required this.key,
      required this.amountCents,
      required this.method,
      required this.userId});

  final String key;
  final int amountCents;
  final String method;
  final int userId;

  double get amount => amountCents / 100;

  Map<String, dynamic> toJson() => {
        'key': key,
        'amount_cents': amountCents,
        'method': method,
        'user_id': userId
      };

  factory PayoutIntent.fromJson(Map<String, dynamic> json) {
    final key = json['key'];
    final cents = json['amount_cents'];
    final method = json['method'];
    final userId = json['user_id'];
    if (key is! String ||
        key.isEmpty ||
        key.length > 120 ||
        cents is! int ||
        cents <= 0 ||
        userId is! int ||
        userId <= 0 ||
        method is! String ||
        !const {'bank_transfer', 'wallet', 'cash_pickup'}.contains(method)) {
      throw const FormatException(
          'تعذر قراءة مرجع طلب التحويل المحفوظ؛ يلزم التواصل مع الدعم.');
    }
    return PayoutIntent(
        key: key, amountCents: cents, method: method, userId: userId);
  }
}

abstract class PayoutIntentStore {
  Future<PayoutIntent?> read(String scope);
  Future<void> write(String scope, PayoutIntent intent);
  Future<void> remove(String scope);
}

/// Separate per API origin and authenticated user, surviving sign-out and app
/// restarts. If secure storage fails or is corrupted, callers must fail closed.
class SecurePayoutIntentStore implements PayoutIntentStore {
  SecurePayoutIntentStore({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
                aOptions: AndroidOptions(encryptedSharedPreferences: true));

  final FlutterSecureStorage _storage;
  String _key(String scope) =>
      'aurexsafe_payout_v1_${base64Url.encode(utf8.encode(scope)).replaceAll('=', '')}';

  @override
  Future<PayoutIntent?> read(String scope) async {
    final value = await _storage.read(key: _key(scope));
    if (value == null) return null;
    final decoded = jsonDecode(value);
    if (decoded is! Map) {
      throw const FormatException('مرجع طلب التحويل المحفوظ غير صالح.');
    }
    return PayoutIntent.fromJson(Map<String, dynamic>.from(decoded));
  }

  @override
  Future<void> write(String scope, PayoutIntent intent) =>
      _storage.write(key: _key(scope), value: jsonEncode(intent.toJson()));

  @override
  Future<void> remove(String scope) => _storage.delete(key: _key(scope));
}

/// Persists BEFORE sending. Any ambiguous/network/validation response keeps
/// the same intent; a retry resends exactly that key, amount and method.
/// This is not an offline payment queue: retries happen only by user action.
class DurablePayoutCoordinator {
  DurablePayoutCoordinator({required this.store, required this.send});

  final PayoutIntentStore store;
  final Future<DeliveryPayoutModel> Function(PayoutIntent intent) send;
  static final Map<String, Future<void>> _tails = {};

  static Future<T> _locked<T>(String scope, Future<T> Function() action) async {
    // Queueing a second begin behind a successful first begin would see an
    // empty store and create a second payout. Reject overlapping operations.
    if (_tails.containsKey(scope)) {
      throw StateError(
          'يوجد طلب تحويل قيد التنفيذ؛ انتظر نتيجة المحاولة الحالية.');
    }
    final done = Completer<void>();
    final tail = done.future;
    _tails[scope] = tail;
    try {
      return await action();
    } finally {
      done.complete();
      if (identical(_tails[scope], tail)) _tails.remove(scope);
    }
  }

  Future<PayoutIntent?> pending(String scope) => store.read(scope);

  Future<DeliveryPayoutModel> begin(String scope,
          {required int userId,
          required int amountCents,
          required String method}) =>
      _locked(scope, () async {
        if (await store.read(scope) != null) {
          throw StateError(
              'يوجد طلب تحويل لم تُحسم نتيجته؛ أعد محاولة المرجع المحفوظ.');
        }
        final random = Random.secure();
        final randomHex = List.generate(16,
                (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'))
            .join();
        final intent = PayoutIntent(
            key: 'payout-$randomHex',
            amountCents: amountCents,
            method: method,
            userId: userId);
        // Validate even locally constructed data before persisting it.
        PayoutIntent.fromJson(intent.toJson());
        await store.write(scope, intent);
        final persisted = await store.read(scope);
        if (persisted == null ||
            jsonEncode(persisted.toJson()) != jsonEncode(intent.toJson())) {
          throw StateError('تعذر حفظ مرجع الطلب بأمان؛ لم يُرسل الطلب.');
        }
        return _sendAndClear(scope, intent);
      });

  Future<DeliveryPayoutModel> retry(String scope, {required int userId}) =>
      _locked(scope, () async {
        final intent = await store.read(scope);
        if (intent == null) {
          throw StateError('لا يوجد مرجع طلب محفوظ لإعادة التحقق.');
        }
        if (intent.userId != userId) {
          throw StateError('مرجع التحويل مرتبط بحساب مختلف؛ تواصل مع الدعم.');
        }
        return _sendAndClear(scope, intent);
      });

  Future<DeliveryPayoutModel> _sendAndClear(
      String scope, PayoutIntent intent) async {
    final result = await send(intent);
    // A malformed 2xx response is not evidence that a payout was created.
    if (result.id <= 0 ||
        (result.amount * 100).round() != intent.amountCents ||
        result.reference == null ||
        result.reference!.trim().isEmpty) {
      throw StateError('استجابة التحويل غير مكتملة؛ لم تتأكد نتيجة الطلب.');
    }
    await store.remove(scope);
    return result;
  }
}
