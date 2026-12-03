import 'dart:async';
import 'dart:convert';

import 'package:aurexsafe_vendor/core/network/api_client.dart';
import 'package:aurexsafe_vendor/core/storage/token_storage.dart';
import 'package:aurexsafe_vendor/features/vendor_account/vendor_account.dart';
import 'package:aurexsafe_vendor/features/vendor_account/withdrawal_intent.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class MemoryWithdrawalStore implements WithdrawalIntentStore {
  final Map<String, WithdrawalIntent> values = {};
  bool failWrite = false;
  @override
  Future<WithdrawalIntent?> read(String scope) async => values[scope];
  @override
  Future<void> write(String scope, WithdrawalIntent intent) async {
    if (failWrite) throw StateError('synthetic storage failure');
    values[scope] = intent;
  }
  @override
  Future<void> remove(String scope) async => values.remove(scope);
}

class SyntheticTokenStorage extends TokenStorage {
  @override
  Future<String?> readToken() async => 'synthetic-token';
}

Map<String, dynamic> receipt(WithdrawalIntent intent, {int id = 8}) => {
      'id': id, 'status': 'requested', 'amount': intent.amount, 'requested_by': intent.userId,
    };

void main() {
  test('lost response survives restart and retry is the exact same request in the same scope', () async {
    final store = MemoryWithdrawalStore();
    final sent = <WithdrawalIntent>[];
    var lost = true;
    Future<Map<String, dynamic>> send(WithdrawalIntent intent) async {
      sent.add(intent);
      if (lost) { lost = false; throw TimeoutException('synthetic lost response'); }
      return receipt(intent);
    }
    final first = DurableWithdrawalCoordinator(store: store, send: send);
    await expectLater(first.begin('env|user:1', userId: 1, amountCents: 5000, reason: 'test'), throwsA(isA<TimeoutException>()));
    expect(await first.pending('env|user:1'), isNotNull);
    expect(await first.pending('env|user:2'), isNull);
    final restarted = DurableWithdrawalCoordinator(store: store, send: send);
    await expectLater(restarted.begin('env|user:1', userId: 1, amountCents: 6000, reason: ''), throwsStateError);
    await expectLater(restarted.retry('env|user:1', userId: 2), throwsStateError);
    expect((await restarted.retry('env|user:1', userId: 1))['id'], 8);
    expect(sent.length, 2);
    expect(sent[0].toJson(), sent[1].toJson());
    expect(await restarted.pending('env|user:1'), isNull);
  });

  test('storage errors prevent sending and malformed receipts retain the intent', () async {
    final store = MemoryWithdrawalStore()..failWrite = true;
    var calls = 0;
    final coordinator = DurableWithdrawalCoordinator(store: store, send: (intent) async {
      calls++;
      return receipt(intent, id: 0);
    });
    await expectLater(coordinator.begin('scope', userId: 1, amountCents: 100, reason: ''), throwsStateError);
    expect(calls, 0);
    store.failWrite = false;
    await expectLater(coordinator.begin('scope', userId: 1, amountCents: 100, reason: ''), throwsStateError);
    expect(calls, 1);
    expect(await coordinator.pending('scope'), isNotNull);
    expect(() => WithdrawalIntent.fromJson({'key': 'x', 'user_id': 1, 'amount_cents': 100}), throwsFormatException);
  });

  test('overlapping requests in the same isolate cannot create a second intent', () async {
    final store = MemoryWithdrawalStore();
    final gate = Completer<void>();
    final sent = <WithdrawalIntent>[];
    final coordinator = DurableWithdrawalCoordinator(store: store, send: (intent) async {
      sent.add(intent);
      await gate.future;
      return receipt(intent);
    });
    final first = coordinator.begin('scope', userId: 1, amountCents: 100, reason: '');
    await Future<void>.delayed(Duration.zero);
    await expectLater(coordinator.begin('scope', userId: 1, amountCents: 200, reason: ''), throwsStateError);
    gate.complete();
    await first;
    expect(sent.length, 1);
    expect(await coordinator.pending('scope'), isNull);
  });

  testWidgets('wallet retains a lost withdrawal response after reopening and retries the same payload', (tester) async {
    final store = MemoryWithdrawalStore();
    final attempts = <Map<String, dynamic>>[];
    var loseFirst = true;
    final client = MockClient((request) async {
      expect(request.headers['Authorization'], 'Bearer synthetic-token');
      if (request.url.path.endsWith('/vendor/profile')) {
        return http.Response(jsonEncode({'data': {'user': {'id': 42}}}), 200);
      }
      if (request.method == 'GET' && request.url.path.endsWith('/vendor/wallet')) {
        return http.Response(jsonEncode({'data': {
          'balance': 100, 'available_balance': 80, 'pending_balance': 0, 'lifetime_earnings': 100,
          'total_withdrawn': 0, 'can_request_withdrawal': true,
          'transactions': [], 'withdrawals': [], 'commissions': [],
        }}), 200);
      }
      if (request.method == 'POST' && request.url.path.endsWith('/vendor/wallet/withdrawals')) {
        final body = Map<String, dynamic>.from(jsonDecode(request.body) as Map);
        attempts.add(body);
        if (loseFirst) {
          loseFirst = false;
          throw http.ClientException('synthetic response lost after server commit');
        }
        return http.Response(jsonEncode({'success': true, 'data': {
          'id': 8, 'status': 'requested', 'amount': body['amount'], 'requested_by': 42,
        }}), 200);
      }
      return http.Response('{}', 404);
    });
    final api = ApiClient(client: client, tokenStorage: SyntheticTokenStorage(), baseUrl: 'https://example.test/api');
    Widget screen() => MaterialApp(home: Directionality(
      textDirection: TextDirection.rtl,
      child: VendorWalletScreen(apiClient: api, intentStore: store),
    ));
    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();
    expect(find.text('80 ر.س'), findsOneWidget);
    await tester.tap(find.text('طلب سحب'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '50.25');
    await tester.enterText(find.byType(TextField).last, 'synthetic');
    await tester.tap(find.text('تأكيد طلب السحب'));
    await tester.pumpAndSettle();
    expect(attempts.length, 1);
    expect(find.text('إعادة التحقق من طلب السحب'), findsOneWidget);
    expect(store.values, hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();
    await tester.tap(find.text('إعادة التحقق من طلب السحب'));
    await tester.pumpAndSettle();
    expect(attempts.length, 2);
    expect(attempts[0], attempts[1]);
    expect(attempts[1]['expected_user_id'], 42);
    expect(store.values, isEmpty);
    expect(find.text('طلب سحب'), findsOneWidget);
    expect(tester.takeException(), isNull);
    client.close();
  });
}
