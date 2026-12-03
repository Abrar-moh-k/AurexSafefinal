import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'models/payment_model.dart';

/// The exact identity of a payment request whose result may be unknown.
class CustomerPaymentIntent {
  const CustomerPaymentIntent({
    required this.key,
    required this.userId,
    required this.orderId,
    required this.provider,
    required this.paymentProofUrl,
  });

  final String key;
  final int userId;
  final int orderId;
  final String provider;
  final String? paymentProofUrl;

  Map<String, dynamic> toJson() => {
        'key': key,
        'user_id': userId,
        'order_id': orderId,
        'provider': provider,
        'payment_proof_url': paymentProofUrl,
      };

  factory CustomerPaymentIntent.fromJson(Map<String, dynamic> json) {
    final key = json['key'];
    final user = json['user_id'];
    final order = json['order_id'];
    final provider = json['provider'];
    final proof = json['payment_proof_url'];
    if (key is! String || !RegExp(r'^pay-[0-9a-f]{32}$').hasMatch(key) ||
        user is! int || user <= 0 || order is! int || order <= 0 ||
        !const {'cash_on_delivery', 'bank_transfer', 'online_gateway'}.contains(provider) ||
        (proof != null && (proof is! String || proof.isEmpty || proof.length > 500))) {
      throw const FormatException('مرجع الدفع المحفوظ غير صالح؛ تواصل مع الدعم.');
    }
    return CustomerPaymentIntent(
      key: key,
      userId: user,
      orderId: order,
      provider: provider as String,
      paymentProofUrl: proof as String?,
    );
  }
}

abstract class CustomerPaymentIntentStore {
  Future<CustomerPaymentIntent?> read(String scope);
  Future<void> write(String scope, CustomerPaymentIntent intent);
  Future<void> remove(String scope);
}

/// Retained across restart/logout and scoped to API environment, user and order.
/// Storage failure must block a new payment rather than discard the key.
class SecureCustomerPaymentIntentStore implements CustomerPaymentIntentStore {
  SecureCustomerPaymentIntentStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));

  final FlutterSecureStorage _storage;

  String _key(String scope) =>
      'aurexsafe_customer_payment_v1_${base64Url.encode(utf8.encode(scope)).replaceAll('=', '')}';

  @override
  Future<CustomerPaymentIntent?> read(String scope) async {
    final value = await _storage.read(key: _key(scope));
    if (value == null) return null;
    final decoded = jsonDecode(value);
    if (decoded is! Map) throw const FormatException('مرجع الدفع المحفوظ غير صالح.');
    return CustomerPaymentIntent.fromJson(Map<String, dynamic>.from(decoded));
  }

  @override
  Future<void> write(String scope, CustomerPaymentIntent intent) =>
      _storage.write(key: _key(scope), value: jsonEncode(intent.toJson()));

  @override
  Future<void> remove(String scope) => _storage.delete(key: _key(scope));
}

class DurableCustomerPaymentCoordinator {
  DurableCustomerPaymentCoordinator({required this.store, required this.send});

  final CustomerPaymentIntentStore store;
  final Future<PaymentModel> Function(CustomerPaymentIntent intent) send;
  // Protects overlapping screens in one Dart isolate; the backend remains the
  // authoritative guard against concurrent requests from different processes.
  static final Set<String> _inFlight = <String>{};

  static String scopeFor(String environment, int userId, int orderId) =>
      '$environment|customer:$userId|order:$orderId';

  static Future<T> _locked<T>(String scope, Future<T> Function() action) async {
    if (!_inFlight.add(scope)) throw StateError('توجد محاولة دفع قيد التنفيذ؛ انتظر نتيجتها.');
    try {
      return await action();
    } finally {
      _inFlight.remove(scope);
    }
  }

  Future<CustomerPaymentIntent?> pending(String scope, {required int userId, required int orderId}) async {
    final intent = await store.read(scope);
    if (intent != null && (intent.userId != userId || intent.orderId != orderId)) {
      throw StateError('مرجع الدفع مرتبط بحساب أو طلب مختلف؛ تواصل مع الدعم.');
    }
    return intent;
  }

  Future<PaymentModel> begin(String scope, {
    required int userId,
    required int orderId,
    required String provider,
    String? paymentProofUrl,
  }) => _locked(scope, () async {
        if (await store.read(scope) != null) {
          throw StateError('توجد محاولة دفع محفوظة؛ أعد التحقق منها بالمرجع نفسه.');
        }
        final random = Random.secure();
        final hex = List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
        final proof = paymentProofUrl?.trim();
        final intent = CustomerPaymentIntent.fromJson({
          'key': 'pay-$hex',
          'user_id': userId,
          'order_id': orderId,
          'provider': provider,
          'payment_proof_url': proof == null || proof.isEmpty ? null : proof,
        });
        await store.write(scope, intent);
        final persisted = await pending(scope, userId: userId, orderId: orderId);
        if (persisted == null || jsonEncode(persisted.toJson()) != jsonEncode(intent.toJson())) {
          throw StateError('تعذر حفظ مرجع الدفع بأمان؛ لم يُرسل الطلب.');
        }
        return _sendAndClear(scope, intent);
      });

  Future<PaymentModel> retry(String scope, {required int userId, required int orderId}) =>
      _locked(scope, () async {
        final intent = await pending(scope, userId: userId, orderId: orderId);
        if (intent == null) throw StateError('لا توجد محاولة محفوظة لإعادة التحقق.');
        return _sendAndClear(scope, intent);
      });

  Future<PaymentModel> _sendAndClear(String scope, CustomerPaymentIntent intent) async {
    final receipt = await send(intent);
    final providerMatches = intent.provider == 'online_gateway'
        ? !const {'cash_on_delivery', 'bank_transfer'}.contains(receipt.provider)
        : receipt.provider == intent.provider;
    if (receipt.id <= 0 || receipt.orderId != intent.orderId || receipt.customerId != intent.userId ||
        receipt.idempotencyKey != intent.key || receipt.requestedProvider != intent.provider ||
        !providerMatches || receipt.paymentProofUrl != intent.paymentProofUrl ||
        (receipt.requiresReconciliation && intent.provider != 'online_gateway') ||
        !receipt.amount.isFinite || receipt.amount < 0 || receipt.currency.trim().isEmpty ||
        !const {'initiated', 'pending', 'paid', 'failed', 'cancelled', 'refunded'}.contains(receipt.status)) {
      throw StateError('إيصال الدفع لا يطابق المحاولة المحفوظة؛ تواصل مع الدعم.');
    }
    final stillStored = await pending(scope, userId: intent.userId, orderId: intent.orderId);
    if (stillStored == null || jsonEncode(stillStored.toJson()) != jsonEncode(intent.toJson())) {
      throw StateError('تغيّر مرجع الدفع المحفوظ؛ تواصل مع الدعم.');
    }
    // A 202-style local reservation can be acknowledged while its provider
    // result is unknown. Keep the same key until that state is reconciled.
    if (receipt.requiresReconciliation) return receipt;
    await store.remove(scope);
    if (await store.read(scope) != null) {
      throw StateError('تعذر تحديث مرجع الدفع المحفوظ؛ أعد التحقق منه.');
    }
    return receipt;
  }
}
