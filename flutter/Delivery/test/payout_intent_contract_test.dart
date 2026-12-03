import 'dart:async';

import 'package:aurexsafe_delivery/core/theme/app_theme.dart';
import 'package:aurexsafe_delivery/features/wallet/payout_intent.dart';
import 'package:aurexsafe_delivery/features/wallet/screens/wallet_screen.dart';
import 'package:aurexsafe_delivery/models/delivery_model.dart';
import 'package:aurexsafe_delivery/models/delivery_ops_models.dart';
import 'package:aurexsafe_delivery/services/delivery_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class MemoryIntents implements PayoutIntentStore {
  final Map<String, PayoutIntent> values = {};
  bool failWrite = false;
  @override
  Future<PayoutIntent?> read(String scope) async => values[scope];
  @override
  Future<void> write(String scope, PayoutIntent intent) async {
    if (failWrite) throw StateError('storage unavailable');
    values[scope] = intent;
  }

  @override
  Future<void> remove(String scope) async => values.remove(scope);
}

DeliveryPayoutModel payout(PayoutIntent intent, {int id = 9}) =>
    DeliveryPayoutModel(
      id: id,
      amount: intent.amount,
      netAmount: intent.amount - 0.5,
      fee: 0.5,
      status: 'pending',
      statusLabel: 'قيد المراجعة',
      reference: 'DPO-SYNTHETIC',
    );

class SyntheticWalletService extends DeliveryService {
  final List<PayoutIntent> attempts = [];
  bool firstResponseLost = true;
  @override
  String get payoutScopeBaseUrl => 'https://synthetic.test/api';
  @override
  Future<DeliveryDriverProfile> me() async => DeliveryDriverProfile.fromJson(
      {'id': 42, 'name': 'Synthetic', 'status': 'active'});
  @override
  Future<EarningsSummary> earningsSummary() async =>
      EarningsSummary.fromJson({'available_balance': 50, 'payout_min': 20});
  @override
  Future<WalletSummary> wallet() async => WalletSummary.fromJson(
      {'has_payout_method': true, 'payout_method': 'bank_transfer'});
  @override
  Future<List<WalletTransaction>> transactions() async => [];
  @override
  Future<List<DeliveryPayoutModel>> payouts() async => [];
  @override
  Future<DeliveryPayoutModel> requestPayout(
      {required double amount,
      String? method,
      String? notes,
      required String idempotencyKey,
      required int expectedUserId}) async {
    final intent = PayoutIntent(
        key: idempotencyKey,
        amountCents: (amount * 100).round(),
        method: method!,
        userId: expectedUserId);
    attempts.add(intent);
    if (firstResponseLost) {
      firstResponseLost = false;
      throw TimeoutException('synthetic lost response after server commit');
    }
    return payout(intent);
  }
}

void main() {
  test(
      'lost response persists exact request across coordinator restart; another account is isolated',
      () async {
    final store = MemoryIntents();
    final sent = <PayoutIntent>[];
    var first = true;
    Future<DeliveryPayoutModel> send(PayoutIntent intent) async {
      sent.add(intent);
      if (first) {
        first = false;
        throw TimeoutException('lost');
      }
      return payout(intent);
    }

    final initial = DurablePayoutCoordinator(store: store, send: send);
    await expectLater(
        initial.begin('env|user:1',
            userId: 1, amountCents: 3000, method: 'bank_transfer'),
        throwsA(isA<TimeoutException>()));
    final stored = await initial.pending('env|user:1');
    expect(stored, isNotNull);
    expect(await initial.pending('env|user:2'), isNull);
    final restarted = DurablePayoutCoordinator(store: store, send: send);
    await expectLater(
        restarted.begin('env|user:1',
            userId: 1, amountCents: 4000, method: 'wallet'),
        throwsStateError);
    await expectLater(
        restarted.retry('env|user:1', userId: 2), throwsStateError);
    final result = await restarted.retry('env|user:1', userId: 1);
    expect(result.id, 9);
    expect(sent.length, 2);
    expect(sent[0].toJson(), sent[1].toJson());
    expect(await restarted.pending('env|user:1'), isNull);
  });

  test(
      'storage failure prevents sending and malformed response retains the intent',
      () async {
    final store = MemoryIntents()..failWrite = true;
    var calls = 0;
    final coordinator = DurablePayoutCoordinator(
        store: store,
        send: (intent) async {
          calls++;
          return payout(intent, id: 0);
        });
    await expectLater(
        coordinator.begin('scope',
            userId: 1, amountCents: 2000, method: 'wallet'),
        throwsStateError);
    expect(calls, 0);
    store.failWrite = false;
    await expectLater(
        coordinator.begin('scope',
            userId: 1, amountCents: 2000, method: 'wallet'),
        throwsStateError);
    expect(calls, 1);
    expect(await coordinator.pending('scope'), isNotNull);
    expect(
        () => PayoutIntent.fromJson(
            {'key': 'x', 'amount_cents': 2000, 'method': 'wallet'}),
        throwsFormatException);
  });

  testWidgets(
      'wallet keeps unknown result after reopening and retries only the same intent',
      (tester) async {
    final store = MemoryIntents();
    final service = SyntheticWalletService();
    Widget screen() => MaterialApp(
          theme: AurexDeliveryTheme.light(),
          home: Directionality(
              textDirection: TextDirection.rtl,
              child:
                  DeliveryWalletScreen(service: service, intentStore: store)),
        );
    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();
    await tester.tap(find.text('طلب تحويل'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأكيد الطلب'));
    await tester.pumpAndSettle();
    expect(service.attempts.length, 1);
    expect(find.text('إعادة التحقق من الطلب السابق'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();
    expect(find.text('إعادة التحقق من الطلب السابق'), findsOneWidget);
    await tester.tap(find.text('إعادة التحقق من الطلب السابق'));
    await tester.pumpAndSettle();
    expect(service.attempts.length, 2);
    expect(service.attempts[0].toJson(), service.attempts[1].toJson());
    expect(find.text('طلب تحويل'), findsOneWidget);
    expect(store.values, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
