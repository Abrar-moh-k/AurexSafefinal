import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// An outcome may be unknown after a timeout. Its identity, amount and reason
/// must not change when the stored key is retried.
class WithdrawalIntent {
  const WithdrawalIntent({required this.key, required this.userId, required this.amountCents, required this.reason});

  final String key;
  final int userId;
  final int amountCents;
  final String reason;
  double get amount => amountCents / 100;

  Map<String, dynamic> toJson() => {
        'key': key,
        'user_id': userId,
        'amount_cents': amountCents,
        'reason': reason,
      };

  factory WithdrawalIntent.fromJson(Map<String, dynamic> json) {
    final key = json['key'];
    final userId = json['user_id'];
    final amount = json['amount_cents'];
    final reason = json['reason'];
    if (key is! String || key.isEmpty || key.length > 100 ||
        userId is! int || userId <= 0 || amount is! int || amount < 100 || amount > 999999999999 ||
        reason is! String || reason.length > 500) {
      throw const FormatException('تعذر قراءة مرجع السحب المحفوظ؛ تواصل مع الدعم.');
    }
    return WithdrawalIntent(key: key, userId: userId, amountCents: amount, reason: reason);
  }
}

abstract class WithdrawalIntentStore {
  Future<WithdrawalIntent?> read(String scope);
  Future<void> write(String scope, WithdrawalIntent intent);
  Future<void> remove(String scope);
}

/// Scoped by API environment and authenticated user; persists across restarts
/// and logout. Storage errors must block a new request rather than lose a key.
class SecureWithdrawalIntentStore implements WithdrawalIntentStore {
  SecureWithdrawalIntentStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));
  final FlutterSecureStorage _storage;

  String _key(String scope) => 'aurexsafe_vendor_withdrawal_v1_${base64Url.encode(utf8.encode(scope)).replaceAll('=', '')}';

  @override
  Future<WithdrawalIntent?> read(String scope) async {
    final value = await _storage.read(key: _key(scope));
    if (value == null) return null;
    final decoded = jsonDecode(value);
    if (decoded is! Map) throw const FormatException('مرجع السحب المحفوظ غير صالح.');
    return WithdrawalIntent.fromJson(Map<String, dynamic>.from(decoded));
  }

  @override
  Future<void> write(String scope, WithdrawalIntent intent) => _storage.write(key: _key(scope), value: jsonEncode(intent.toJson()));

  @override
  Future<void> remove(String scope) => _storage.delete(key: _key(scope));
}

class DurableWithdrawalCoordinator {
  DurableWithdrawalCoordinator({required this.store, required this.send});
  final WithdrawalIntentStore store;
  final Future<Map<String, dynamic>> Function(WithdrawalIntent intent) send;
  static final Set<String> _inFlight = <String>{};

  static Future<T> _locked<T>(String scope, Future<T> Function() action) async {
    if (!_inFlight.add(scope)) throw StateError('يوجد طلب سحب قيد التنفيذ؛ انتظر نتيجته.');
    try {
      return await action();
    } finally {
      _inFlight.remove(scope);
    }
  }

  Future<WithdrawalIntent?> pending(String scope) => store.read(scope);

  Future<Map<String, dynamic>> begin(String scope, {required int userId, required int amountCents, required String reason}) =>
      _locked(scope, () async {
        if (await store.read(scope) != null) throw StateError('يوجد طلب سحب لم تتأكد نتيجته؛ أعد التحقق من المرجع المحفوظ.');
        final random = Random.secure();
        final hex = List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
        final intent = WithdrawalIntent.fromJson({
          'key': 'wd-$hex', 'user_id': userId, 'amount_cents': amountCents, 'reason': reason,
        });
        await store.write(scope, intent);
        final persisted = await store.read(scope);
        if (persisted == null || jsonEncode(persisted.toJson()) != jsonEncode(intent.toJson())) {
          throw StateError('تعذر حفظ مرجع السحب بأمان؛ لم يُرسل الطلب.');
        }
        return _sendAndClear(scope, intent);
      });

  Future<Map<String, dynamic>> retry(String scope, {required int userId}) => _locked(scope, () async {
        final intent = await store.read(scope);
        if (intent == null) throw StateError('لا يوجد طلب محفوظ لإعادة التحقق.');
        if (intent.userId != userId) throw StateError('مرجع السحب مرتبط بحساب مختلف؛ تواصل مع الدعم.');
        return _sendAndClear(scope, intent);
      });

  Future<Map<String, dynamic>> _sendAndClear(String scope, WithdrawalIntent intent) async {
    final result = await send(intent);
    final id = int.tryParse('${result['id']}');
    final user = int.tryParse('${result['requested_by']}');
    final amount = num.tryParse('${result['amount']}');
    final status = result['status'];
    // A malformed 2xx is not evidence that the intended request exists.
    if (id == null || id <= 0 || user != intent.userId || amount == null ||
        (amount * 100).round() != intent.amountCents || status is! String || status.trim().isEmpty) {
      throw StateError('استجابة السحب غير مكتملة؛ لم تتأكد نتيجة الطلب.');
    }
    await store.remove(scope);
    return result;
  }
}
