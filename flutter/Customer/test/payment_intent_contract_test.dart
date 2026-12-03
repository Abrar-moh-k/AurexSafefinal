import 'dart:async';
import 'dart:convert';

import 'package:aurexsafe_customer/core/network/api_client.dart';
import 'package:aurexsafe_customer/core/storage/token_storage.dart';
import 'package:aurexsafe_customer/features/payment/controllers/payment_controller.dart';
import 'package:aurexsafe_customer/features/payment/models/payment_model.dart';
import 'package:aurexsafe_customer/features/payment/payment_intent.dart';
import 'package:aurexsafe_customer/features/payment/screens/payment_screen.dart';
import 'package:aurexsafe_customer/features/payment/services/payment_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class MemoryPaymentStore implements CustomerPaymentIntentStore {
  final Map<String, CustomerPaymentIntent> values = {};
  bool failWrite = false;
  bool failRead = false;
  bool failRemove = false;
  bool discardWrite = false;

  @override
  Future<CustomerPaymentIntent?> read(String scope) async {
    if (failRead) throw StateError('synthetic storage error');
    return values[scope];
  }

  @override
  Future<void> write(String scope, CustomerPaymentIntent intent) async {
    if (failWrite) throw StateError('synthetic storage error');
    if (!discardWrite) values[scope] = intent;
  }

  @override
  Future<void> remove(String scope) async {
    if (failRemove) throw StateError('synthetic storage error');
    values.remove(scope);
  }
}

class SyntheticTokenStorage extends TokenStorage {
  @override
  Future<String?> readToken() async => 'synthetic-token';
}

Map<String, dynamic> receiptJson(CustomerPaymentIntent intent, {int id = 9}) => {
      'id': id,
      'order_id': intent.orderId,
      'customer_id': intent.userId,
      'idempotency_key': intent.key,
      'requested_provider': intent.provider,
      'provider': intent.provider == 'online_gateway' ? 'synthetic_gateway' : intent.provider,
      'requires_reconciliation': false,
      'amount': 100.0,
      'currency': 'SAR',
      'status': intent.provider == 'online_gateway' ? 'initiated' : 'pending',
      'payment_proof_url': intent.paymentProofUrl,
    };

PaymentModel receipt(CustomerPaymentIntent intent, {int id = 9}) => PaymentModel.fromJson(receiptJson(intent, id: id));

String scope(int user, int order, [String environment = 'https://example.test/api']) =>
    DurableCustomerPaymentCoordinator.scopeFor(environment, user, order);

void main() {
  test('lost response survives restart and retry preserves key, account, order, provider and proof', () async {
    final store = MemoryPaymentStore();
    final sent = <CustomerPaymentIntent>[];
    var lose = true;
    Future<PaymentModel> send(CustomerPaymentIntent intent) async {
      sent.add(intent);
      if (lose) { lose = false; throw TimeoutException('synthetic lost response'); }
      return receipt(intent);
    }
    final first = DurableCustomerPaymentCoordinator(store: store, send: send);
    final firstScope = scope(7, 11);
    await expectLater(first.begin(firstScope, userId: 7, orderId: 11, provider: 'bank_transfer',
        paymentProofUrl: ' https://example.test/storage/proof.png '), throwsA(isA<TimeoutException>()));
    expect(store.values, hasLength(1));
    expect(await first.pending(scope(8, 11), userId: 8, orderId: 11), isNull);
    expect(await first.pending(scope(7, 12), userId: 7, orderId: 12), isNull);
    expect(await first.pending(scope(7, 11, 'https://other.test/api'), userId: 7, orderId: 11), isNull);
    final restarted = DurableCustomerPaymentCoordinator(store: store, send: send);
    await expectLater(restarted.begin(firstScope, userId: 7, orderId: 11, provider: 'cash_on_delivery'), throwsStateError);
    await expectLater(restarted.retry(firstScope, userId: 8, orderId: 11), throwsStateError);
    final result = await restarted.retry(firstScope, userId: 7, orderId: 11);
    expect(result.id, 9);
    expect(sent, hasLength(2));
    expect(sent[0].toJson(), sent[1].toJson());
    expect(sent[0].paymentProofUrl, 'https://example.test/storage/proof.png');
    expect(store.values, isEmpty);
  });

  test('storage failures and malformed or mismatched receipts never discard the saved intent', () async {
    final store = MemoryPaymentStore()..failWrite = true;
    var calls = 0;
    var valid = false;
    final coordinator = DurableCustomerPaymentCoordinator(store: store, send: (intent) async {
      calls++;
      final data = receiptJson(intent);
      if (!valid) data['customer_id'] = intent.userId + 1;
      return PaymentModel.fromJson(data);
    });
    final firstScope = scope(1, 2);
    await expectLater(coordinator.begin(firstScope, userId: 1, orderId: 2, provider: 'bank_transfer'), throwsStateError);
    expect(calls, 0);
    store.failWrite = false;
    store.discardWrite = true;
    await expectLater(coordinator.begin(firstScope, userId: 1, orderId: 2, provider: 'bank_transfer'), throwsStateError);
    expect(calls, 0);
    store.discardWrite = false;
    await expectLater(coordinator.begin(firstScope, userId: 1, orderId: 2, provider: 'bank_transfer'), throwsStateError);
    expect(calls, 1);
    expect(store.values, hasLength(1));
    valid = true;
    store.failRemove = true;
    await expectLater(coordinator.retry(firstScope, userId: 1, orderId: 2), throwsStateError);
    expect(store.values, hasLength(1));
    store.failRemove = false;
    await coordinator.retry(firstScope, userId: 1, orderId: 2);
    expect(store.values, isEmpty);
    expect(() => CustomerPaymentIntent.fromJson({'key': 'bad', 'user_id': 1, 'order_id': 2}), throwsFormatException);
  });

  test('unknown gateway outcome keeps the same key even after a local reservation is acknowledged', () async {
    final store = MemoryPaymentStore();
    final sent = <CustomerPaymentIntent>[];
    var calls = 0;
    final coordinator = DurableCustomerPaymentCoordinator(store: store, send: (intent) async {
      sent.add(intent);
      calls++;
      if (calls == 1) throw TimeoutException('synthetic uncertain provider outcome');
      final data = receiptJson(intent);
      data['requires_reconciliation'] = calls == 2;
      return PaymentModel.fromJson(data);
    });
    final firstScope = scope(4, 17);
    await expectLater(coordinator.begin(firstScope, userId: 4, orderId: 17, provider: 'online_gateway'),
        throwsA(isA<TimeoutException>()));
    final unresolved = await coordinator.retry(firstScope, userId: 4, orderId: 17);
    expect(unresolved.requiresReconciliation, isTrue);
    expect(store.values, hasLength(1));
    final resolved = await coordinator.retry(firstScope, userId: 4, orderId: 17);
    expect(resolved.requiresReconciliation, isFalse);
    expect(store.values, isEmpty);
    expect(sent.map((intent) => intent.key).toSet(), hasLength(1));
  });

  test('overlapping payment attempts in the same isolate cannot create another key', () async {
    final store = MemoryPaymentStore();
    final entered = Completer<void>();
    final gate = Completer<void>();
    final sent = <CustomerPaymentIntent>[];
    final coordinator = DurableCustomerPaymentCoordinator(store: store, send: (intent) async {
      sent.add(intent);
      entered.complete();
      await gate.future;
      return receipt(intent);
    });
    final firstScope = scope(1, 2);
    final first = coordinator.begin(firstScope, userId: 1, orderId: 2, provider: 'cash_on_delivery');
    await entered.future;
    await expectLater(coordinator.begin(firstScope, userId: 1, orderId: 2, provider: 'bank_transfer'), throwsStateError);
    await expectLater(coordinator.retry(firstScope, userId: 1, orderId: 2), throwsStateError);
    gate.complete();
    await first;
    expect(sent, hasLength(1));
    expect(store.values, isEmpty);
  });

  testWidgets('payment screen reopens after a lost response and retries the exact same request', (tester) async {
    final store = MemoryPaymentStore();
    final attempts = <Map<String, dynamic>>[];
    Map<String, dynamic>? serverPayment;
    var loseFirst = true;
    final client = MockClient((request) async {
      expect(request.headers['Authorization'], 'Bearer synthetic-token');
      if (request.url.path.endsWith('/customer/auth/check')) {
        return http.Response(jsonEncode({'authenticated': true, 'user': {'id': 42, 'role': 'customer'}}), 200);
      }
      if (request.method == 'GET' && request.url.path.endsWith('/customer/orders/13/payment')) {
        expect(request.url.queryParameters['expected_user_id'], '42');
        return http.Response(jsonEncode({'success': true, 'data': serverPayment}), 200);
      }
      if (request.method == 'POST' && request.url.path.endsWith('/customer/orders/13/payments/intent')) {
        final body = Map<String, dynamic>.from(jsonDecode(request.body) as Map);
        attempts.add(body);
        final intent = CustomerPaymentIntent.fromJson({
          'key': body['idempotency_key'], 'user_id': body['expected_user_id'], 'order_id': 13,
          'provider': body['provider'], 'payment_proof_url': body['payment_proof_url'],
        });
        serverPayment = receiptJson(intent);
        if (loseFirst) {
          loseFirst = false;
          throw http.ClientException('synthetic response lost after server commit');
        }
        return http.Response(jsonEncode({'success': true, 'data': serverPayment}), 200);
      }
      return http.Response('{}', 404);
    });
    final api = ApiClient(client: client, tokenStorage: SyntheticTokenStorage(), baseUrl: 'https://example.test/api');
    PaymentController controller() => PaymentController(service: PaymentService(apiClient: api), intentStore: store);
    Widget screen(PaymentController value, {String provider = 'bank_transfer'}) => MaterialApp(home: Directionality(
      textDirection: TextDirection.rtl, child: PaymentScreen(orderId: 13, provider: provider, controller: value),
    ));
    final first = controller();
    await tester.pumpWidget(screen(first));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تسجيل محاولة التحويل للمراجعة'));
    await tester.pumpAndSettle();
    expect(attempts, hasLength(1));
    expect(store.values, hasLength(1));
    expect(find.text('إعادة التحقق من محاولة الدفع'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    first.dispose();
    final restarted = controller();
    // A changed route argument must not mutate the persisted provider.
    await tester.pumpWidget(screen(restarted, provider: 'cash_on_delivery'));
    await tester.pumpAndSettle();
    expect(find.text('إعادة التحقق من محاولة الدفع'), findsOneWidget);
    await tester.tap(find.text('إعادة التحقق من محاولة الدفع'));
    await tester.pumpAndSettle();
    expect(attempts, hasLength(2));
    expect(attempts[0], attempts[1]);
    expect(attempts[1]['expected_user_id'], 42);
    expect(store.values, isEmpty);
    expect(restarted.payment?.status, 'pending');
    expect(find.text('إعادة التحقق من محاولة الدفع'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    restarted.dispose();
    client.close();
  });

  test('controller keeps the saved key on an unresolved 202 until the provider reservation is reconciled', () async {
    final store = MemoryPaymentStore();
    final attempts = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/customer/auth/check')) {
        return http.Response(jsonEncode({'authenticated': true, 'user': {'id': 42, 'role': 'customer'}}), 200);
      }
      if (request.method == 'GET') return http.Response(jsonEncode({'success': true, 'data': null}), 200);
      final body = Map<String, dynamic>.from(jsonDecode(request.body) as Map);
      attempts.add(body);
      if (attempts.length == 1) return http.Response(jsonEncode({'success': false, 'message': 'unknown'}), 502);
      final intent = CustomerPaymentIntent.fromJson({
        'key': body['idempotency_key'], 'user_id': body['expected_user_id'], 'order_id': 13,
        'provider': body['provider'], 'payment_proof_url': body['payment_proof_url'],
      });
      final data = receiptJson(intent)..['requires_reconciliation'] = attempts.length == 2;
      return http.Response(jsonEncode({'success': true, 'data': data}), attempts.length == 2 ? 202 : 200);
    });
    final api = ApiClient(client: client, tokenStorage: SyntheticTokenStorage(), baseUrl: 'https://example.test/api');
    final controller = PaymentController(service: PaymentService(apiClient: api), intentStore: store);
    await controller.load(13);
    expect(await controller.initiate(13, provider: 'online_gateway'), isFalse);
    expect(await controller.initiate(13, provider: 'cash_on_delivery'), isTrue);
    expect(controller.hasPendingIntent, isTrue);
    expect(controller.payment?.requiresReconciliation, isTrue);
    expect(store.values, hasLength(1));
    expect(await controller.initiate(13), isTrue);
    expect(controller.hasPendingIntent, isFalse);
    expect(store.values, isEmpty);
    expect(attempts, hasLength(3));
    expect(attempts[0], attempts[1]);
    expect(attempts[1], attempts[2]);
    controller.dispose();
    client.close();
  });

  test('session change is guarded and does not lose the previous account intent', () async {
    final store = MemoryPaymentStore();
    var userId = 42;
    var posts = 0;
    final bodies = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/customer/auth/check')) {
        return http.Response(jsonEncode({'authenticated': true, 'user': {'id': userId, 'role': 'customer'}}), 200);
      }
      if (request.method == 'GET') return http.Response(jsonEncode({'success': true, 'data': null}), 200);
      final body = Map<String, dynamic>.from(jsonDecode(request.body) as Map);
      bodies.add(body);
      posts++;
      userId = 99; // Simulate the server rejecting a switch after identity lookup.
      return http.Response(jsonEncode({'message': 'session changed'}), 409);
    });
    final api = ApiClient(client: client, tokenStorage: SyntheticTokenStorage(), baseUrl: 'https://example.test/api');
    final controller = PaymentController(service: PaymentService(apiClient: api), intentStore: store);
    await controller.load(13);
    expect(await controller.initiate(13, provider: 'bank_transfer'), isFalse);
    expect(posts, 1);
    expect(bodies.single['expected_user_id'], 42);
    expect(store.values[scope(42, 13)], isNotNull);
    expect(await controller.initiate(13, provider: 'cash_on_delivery'), isFalse);
    expect(posts, 1);
    expect(controller.payment, isNull);
    expect(store.values[scope(42, 13)], isNotNull);
    controller.dispose();
    client.close();
  });

  test('a switch after server confirmation does not expose the former account receipt', () async {
    final store = MemoryPaymentStore();
    var userId = 42;
    var posts = 0;
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/customer/auth/check')) {
        return http.Response(jsonEncode({'authenticated': true, 'user': {'id': userId, 'role': 'customer'}}), 200);
      }
      if (request.method == 'GET') return http.Response(jsonEncode({'success': true, 'data': null}), 200);
      final body = Map<String, dynamic>.from(jsonDecode(request.body) as Map);
      final intent = CustomerPaymentIntent.fromJson({
        'key': body['idempotency_key'], 'user_id': body['expected_user_id'], 'order_id': 13,
        'provider': body['provider'], 'payment_proof_url': body['payment_proof_url'],
      });
      posts++;
      userId = 99; // Request was committed for 42 but the visible session changed.
      return http.Response(jsonEncode({'success': true, 'data': receiptJson(intent)}), 200);
    });
    final api = ApiClient(client: client, tokenStorage: SyntheticTokenStorage(), baseUrl: 'https://example.test/api');
    final controller = PaymentController(service: PaymentService(apiClient: api), intentStore: store);
    await controller.load(13);
    expect(await controller.initiate(13), isFalse);
    expect(posts, 1);
    expect(controller.payment, isNull);
    expect(controller.canInitiate, isFalse);
    expect(store.values, isEmpty); // Matched receipt was acknowledged by the old account.
    controller.dispose();
    client.close();
  });

  test('unreadable secure storage blocks initiating a payment', () async {
    final store = MemoryPaymentStore()..failRead = true;
    var posts = 0;
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/customer/auth/check')) {
        return http.Response(jsonEncode({'authenticated': true, 'user': {'id': 42, 'role': 'customer'}}), 200);
      }
      if (request.method == 'POST') posts++;
      return http.Response(jsonEncode({'success': true, 'data': null}), 200);
    });
    final api = ApiClient(client: client, tokenStorage: SyntheticTokenStorage(), baseUrl: 'https://example.test/api');
    final controller = PaymentController(service: PaymentService(apiClient: api), intentStore: store);
    await controller.load(13);
    expect(controller.status, PaymentStatus.error);
    expect(controller.canInitiate, isFalse);
    expect(await controller.initiate(13), isFalse);
    expect(posts, 0);
    controller.dispose();
    client.close();
  });

  test('incomplete successful responses block new attempts and keep a sent key', () async {
    final store = MemoryPaymentStore();
    var badFetch = true;
    var posts = 0;
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/customer/auth/check')) {
        return http.Response(jsonEncode({'authenticated': true, 'user': {'id': 42, 'role': 'customer'}}), 200);
      }
      if (request.method == 'GET') {
        return http.Response(jsonEncode(badFetch ? {'success': true} : {'success': true, 'data': null}), 200);
      }
      posts++;
      return http.Response(jsonEncode({'success': true, 'data': {'id': 9}}), 200);
    });
    final api = ApiClient(client: client, tokenStorage: SyntheticTokenStorage(), baseUrl: 'https://example.test/api');
    final controller = PaymentController(service: PaymentService(apiClient: api), intentStore: store);
    await controller.load(13);
    expect(controller.status, PaymentStatus.error);
    expect(controller.canInitiate, isFalse);
    expect(posts, 0);
    badFetch = false;
    await controller.load(13);
    expect(await controller.initiate(13), isFalse);
    expect(posts, 1);
    expect(controller.hasPendingIntent, isTrue);
    expect(store.values, hasLength(1));
    controller.dispose();
    client.close();
  });

  testWidgets('disposing the screen during a request still resolves the intent without notifying a disposed controller', (tester) async {
    final store = MemoryPaymentStore();
    final entered = Completer<void>();
    final gate = Completer<http.Response>();
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/customer/auth/check')) {
        return http.Response(jsonEncode({'authenticated': true, 'user': {'id': 42, 'role': 'customer'}}), 200);
      }
      if (request.method == 'GET') return http.Response(jsonEncode({'success': true, 'data': null}), 200);
      final body = Map<String, dynamic>.from(jsonDecode(request.body) as Map);
      final intent = CustomerPaymentIntent.fromJson({
        'key': body['idempotency_key'], 'user_id': body['expected_user_id'], 'order_id': 13,
        'provider': body['provider'], 'payment_proof_url': body['payment_proof_url'],
      });
      entered.complete();
      await gate.future;
      return http.Response(jsonEncode({'success': true, 'data': receiptJson(intent)}), 200);
    });
    final api = ApiClient(client: client, tokenStorage: SyntheticTokenStorage(), baseUrl: 'https://example.test/api');
    final controller = PaymentController(service: PaymentService(apiClient: api), intentStore: store);
    await tester.pumpWidget(MaterialApp(home: PaymentScreen(orderId: 13, controller: controller)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأكيد الدفع عند الاستلام'));
    await tester.pump();
    await entered.future;
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    gate.complete(http.Response('', 200));
    await tester.pumpAndSettle();
    expect(store.values, isEmpty);
    expect(tester.takeException(), isNull);
    client.close();
  });
}
