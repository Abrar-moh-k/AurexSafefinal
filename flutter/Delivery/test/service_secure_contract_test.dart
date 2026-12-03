import 'dart:async';
import 'dart:convert';

import 'package:aurexsafe_delivery/core/network/api_client.dart';
import 'package:aurexsafe_delivery/core/storage/token_storage.dart';
import 'package:aurexsafe_delivery/core/sync/offline_sync_queue.dart';
import 'package:aurexsafe_delivery/features/wallet/payout_intent.dart';
import 'package:aurexsafe_delivery/services/delivery_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class TestTokens extends TokenStorage {
  TestTokens(this.token);
  String? token;
  @override
  Future<String?> read() async => token;
  @override
  Future<void> save(String value) async {
    token = value;
  }

  @override
  Future<void> clear() async {
    token = null;
  }
}

http.Response jsonResponse(Object body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test(
      'me binds GPS scope to the current token; an account switch during response fails closed',
      () async {
    final tokens = TestTokens('token-A');
    final started = Completer<void>();
    final resume = Completer<void>();
    var first = true;
    final mock = MockClient((request) async {
      expect(request.url.path, '/api/delivery/me');
      if (first) {
        first = false;
        expect(request.headers['authorization'], 'Bearer token-A');
        started.complete();
        await resume.future;
        return jsonResponse({
          'user': {'id': 11, 'name': 'A', 'status': 'active'},
          'driver': {'status': 'active'}
        });
      }
      expect(request.headers['authorization'], 'Bearer token-B');
      return jsonResponse({
        'user': {'id': 22, 'name': 'B', 'status': 'active'},
        'driver': {'status': 'active'}
      });
    });
    addTearDown(mock.close);
    final api = ApiClient(
        baseUrl: 'https://synthetic.test/api/',
        tokenStorage: tokens,
        client: mock);
    final service = DeliveryService(client: api, storage: tokens);
    final pending = service.me();
    await started.future;
    tokens.token = 'token-B';
    resume.complete();
    await expectLater(pending, throwsStateError);
    expect(await service.verifiedLocationUserId(), isNull);
    expect((await service.me()).id, 22);
    expect(await service.verifiedLocationUserId(), 22);
    tokens.token = 'token-C';
    expect(await service.verifiedLocationUserId(), isNull);
  });

  test(
      'GPS requests include the expected account and parse acknowledgement data',
      () async {
    final tokens = TestTokens('token-A');
    final mock = MockClient((request) async {
      expect(request.url.path, '/api/delivery/sync/locations');
      expect(request.headers['authorization'], 'Bearer token-A');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['expected_user_id'], 11);
      expect((body['points'] as List).first['client_event_id'], 'event-1');
      return jsonResponse({
        'success': true,
        'data': {
          'synced': 1,
          'skipped': 1,
          'acknowledged_event_ids': ['event-1'],
          'rejected_event_ids': ['event-2'],
        }
      });
    });
    addTearDown(mock.close);
    final service = DeliveryService(
        client: ApiClient(
            baseUrl: 'https://synthetic.test/api',
            tokenStorage: tokens,
            client: mock),
        storage: tokens);
    final result = await service.syncLocations([
      {'client_event_id': 'event-1'}
    ], expectedUserId: 11);
    expect(result['acknowledged_event_ids'], ['event-1']);
    expect(result['rejected_event_ids'], ['event-2']);
  });

  test('secure GPS store survives coordinator recreation and isolates accounts',
      () async {
    final scopeA = LocationQueueScope(
        apiBaseUrl: 'https://synthetic.test/api', userId: 11);
    final scopeB = LocationQueueScope(
        apiBaseUrl: 'https://synthetic.test/api', userId: 22);
    final first = OfflineLocationSyncQueue(store: SecureLocationQueueStore());
    await first.enqueue(scopeA, deliveryId: 8, latitude: 15, longitude: 44);
    final restarted =
        OfflineLocationSyncQueue(store: SecureLocationQueueStore());
    expect((await restarted.pending(scopeA)).length, 1);
    expect(await restarted.pending(scopeB), isEmpty);
    await restarted.clear(scopeA);
    expect(await first.pending(scopeA), isEmpty);
  });

  test(
      'real payout response parser retains malformed response and replays stored key',
      () async {
    final tokens = TestTokens('token-A');
    final payloads = <Map<String, dynamic>>[];
    final mock = MockClient((request) async {
      expect(request.url.path, '/api/delivery/payouts');
      final body = Map<String, dynamic>.from(jsonDecode(request.body) as Map);
      payloads.add(body);
      expect(body['client_user_id'], 11);
      expect(body['payment_method'], 'wallet');
      return jsonResponse({
        'success': true,
        'data': {
          'id': 9,
          'amount': payloads.length == 1 ? '30.00' : 30.0,
          'fee': 0.30,
          'net_amount': 29.70,
          'payment_method': 'wallet',
          'reference': 'DPO-SYNTHETIC',
          'status': 'pending',
        }
      }, payloads.length == 1 ? 201 : 200);
    });
    addTearDown(mock.close);
    final service = DeliveryService(
        client: ApiClient(
            baseUrl: 'https://synthetic.test/api',
            tokenStorage: tokens,
            client: mock),
        storage: tokens);
    final first = DurablePayoutCoordinator(
        store: SecurePayoutIntentStore(),
        send: (intent) => service.requestPayout(
              amount: intent.amount,
              method: intent.method,
              idempotencyKey: intent.key,
              expectedUserId: intent.userId,
            ));
    const scope = 'https://synthetic.test/api|user:11';
    await expectLater(
        first.begin(scope, userId: 11, amountCents: 3000, method: 'wallet'),
        throwsA(isA<ApiException>()));
    final persisted = await first.pending(scope);
    expect(persisted, isNotNull);
    final restarted = DurablePayoutCoordinator(
        store: SecurePayoutIntentStore(),
        send: (intent) => service.requestPayout(
              amount: intent.amount,
              method: intent.method,
              idempotencyKey: intent.key,
              expectedUserId: intent.userId,
            ));
    expect(await restarted.pending('https://other.test/api|user:11'), isNull);
    expect(
        await restarted.pending('https://synthetic.test/api|user:22'), isNull);
    final result = await restarted.retry(scope, userId: 11);
    expect(result.id, 9);
    expect(result.amount, 30.0);
    expect(payloads, hasLength(2));
    expect(payloads[0], payloads[1]);
    expect(await restarted.pending(scope), isNull);
  });

  test(
      'two concurrent coordinators cannot start two payouts for the same scope',
      () async {
    final tokens = TestTokens('token-A');
    final started = Completer<void>();
    final resume = Completer<void>();
    var sends = 0;
    final mock = MockClient((request) async {
      sends++;
      started.complete();
      await resume.future;
      return jsonResponse({
        'success': true,
        'data': {
          'id': 42,
          'amount': 30.0,
          'fee': 0.3,
          'net_amount': 29.7,
          'status': 'pending',
          'payment_method': 'wallet',
          'reference': 'DPO-42',
        }
      }, 201);
    });
    addTearDown(mock.close);
    final service = DeliveryService(
        client: ApiClient(
            baseUrl: 'https://synthetic.test/api',
            tokenStorage: tokens,
            client: mock),
        storage: tokens);
    DurablePayoutCoordinator coordinator() => DurablePayoutCoordinator(
        store: SecurePayoutIntentStore(),
        send: (intent) => service.requestPayout(
              amount: intent.amount,
              method: intent.method,
              idempotencyKey: intent.key,
              expectedUserId: intent.userId,
            ));
    final one = coordinator();
    final two = coordinator();
    const scope = 'https://synthetic.test/api|user:11';
    final pending =
        one.begin(scope, userId: 11, amountCents: 3000, method: 'wallet');
    await started.future;
    await expectLater(
        two.begin(scope, userId: 11, amountCents: 3000, method: 'wallet'),
        throwsStateError);
    await expectLater(two.retry(scope, userId: 11), throwsStateError);
    resume.complete();
    expect((await pending).id, 42);
    expect(sends, 1);
    expect(await two.pending(scope), isNull);
  });
}
