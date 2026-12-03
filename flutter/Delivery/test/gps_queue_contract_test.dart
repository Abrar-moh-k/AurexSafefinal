import 'dart:async';
import 'dart:convert';

import 'package:aurexsafe_delivery/core/sync/offline_sync_queue.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MemoryLocationStore implements LocationQueueStore {
  final values = <String, String>{};
  bool failWrites = false;
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String? value) async {
    if (failWrites) throw StateError('synthetic storage failure');
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MemoryLocationStore store;
  late OfflineLocationSyncQueue queue;
  late LocationQueueScope a;
  setUp(() {
    store = MemoryLocationStore();
    queue = OfflineLocationSyncQueue(store: store);
    a = LocationQueueScope(apiBaseUrl: 'https://example.test/api/', userId: 1);
  });

  Future<void> add(LocationQueueScope scope, {int deliveryId = 9}) async {
    await queue.enqueue(scope,
        deliveryId: deliveryId, latitude: 15.3, longitude: 44.2);
  }

  test(
      'only explicit acknowledgements are removed; skipped and malformed responses are retained',
      () async {
    await add(a);
    await add(a);
    await add(a);
    final before = await queue.pending(a);
    final removed = await queue.flush(
        a,
        (batch) async => {
              'acknowledged_event_ids': [
                batch[0]['client_event_id'],
                batch[2]['client_event_id']
              ],
              'rejected_event_ids': [batch[1]['client_event_id']],
            });
    expect(removed, 2);
    expect((await queue.pending(a)).map((e) => e.clientEventId),
        [before[1].clientEventId]);
    await expectLater(queue.flush(a, (_) async => {'synced': 1, 'skipped': 0}),
        throwsFormatException);
    expect((await queue.pending(a)).length, 1);
    await expectLater(
        queue.flush(
            a,
            (_) async => {
                  'acknowledged_event_ids': ['unknown-event'],
                  'rejected_event_ids': [],
                }),
        throwsFormatException);
    expect((await queue.pending(a)).length, 1);
    await expectLater(
        queue.flush(
            a,
            (batch) async => {
                  'acknowledged_event_ids': [batch[0]['client_event_id']],
                  'rejected_event_ids': [batch[0]['client_event_id']],
                }),
        throwsFormatException);
    expect((await queue.pending(a)).length, 1);
    await expectLater(
        queue.flush(a, (_) async => throw TimeoutException('ambiguous')),
        throwsA(isA<TimeoutException>()));
    expect((await queue.pending(a)).length, 1);
  });

  test('enqueue and simultaneous flush do not erase points added during upload',
      () async {
    await Future.wait(List.generate(25, (_) => add(a)));
    expect((await queue.pending(a)).length, 25);
    final started = Completer<void>();
    final finish = Completer<void>();
    var uploads = 0;
    Future<Map<String, dynamic>> upload(
        List<Map<String, dynamic>> batch) async {
      uploads++;
      started.complete();
      await finish.future;
      return {
        'acknowledged_event_ids':
            batch.map((e) => e['client_event_id']).toList(),
        'rejected_event_ids': []
      };
    }

    final first = queue.flush(a, upload);
    await started.future;
    final second = queue.flush(a, upload);
    await Future.wait(List.generate(10, (_) => add(a)));
    finish.complete();
    expect(await first, 25);
    expect(await second, 25);
    expect(uploads, 1);
    expect((await queue.pending(a)).length, 10);
  });

  test(
      'scopes isolate accounts and environments without implicitly adopting v1 points',
      () async {
    final b =
        LocationQueueScope(apiBaseUrl: 'https://example.test/api', userId: 2);
    final otherEnvironment =
        LocationQueueScope(apiBaseUrl: 'https://other.test/api', userId: 1);
    final same =
        LocationQueueScope(apiBaseUrl: 'https://EXAMPLE.test/api', userId: 1);
    expect(a.key, same.key);
    expect(a.key, isNot(b.key));
    expect(a.key, isNot(otherEnvironment.key));
    await add(a);
    await add(b);
    expect((await queue.pending(otherEnvironment)), isEmpty);
    expect((await queue.pending(a)).length, 1);
    expect((await queue.pending(b)).length, 1);
    SharedPreferences.setMockInitialValues(
        {'aurexsafe_delivery_offline_gps_queue_v1': '[{"latitude":1}]'});
    expect(await queue.hasLegacyData(), isTrue);
    expect(
        (await SharedPreferences.getInstance())
            .getString('aurexsafe_delivery_offline_gps_queue_v1'),
        '[{"latitude":1}]');
  });

  test('capacity and corrupted or unavailable storage fail closed', () async {
    await Future.wait(
        List.generate(OfflineLocationSyncQueue.maxQueueLength, (_) => add(a)));
    await expectLater(add(a), throwsStateError);
    expect((await queue.pending(a)).length,
        OfflineLocationSyncQueue.maxQueueLength);
    final corruptScope =
        LocationQueueScope(apiBaseUrl: 'https://example.test/api', userId: 5);
    store.values[corruptScope.key] = jsonEncode([
      {'invalid': true}
    ]);
    await expectLater(add(corruptScope), throwsFormatException);
    expect(
        store.values[corruptScope.key],
        jsonEncode([
          {'invalid': true}
        ]));
    final brokenScope =
        LocationQueueScope(apiBaseUrl: 'https://example.test/api', userId: 6);
    store.failWrites = true;
    await expectLater(add(brokenScope), throwsStateError);
    expect(store.values[brokenScope.key], isNull);
  });

  test(
      'unacknowledged early batch is deferred so later points can be attempted',
      () async {
    await Future.wait(List.generate(105, (_) => add(a)));
    final ids = (await queue.pending(a)).map((e) => e.clientEventId).toList();
    expect(
        await queue.flush(
            a,
            (batch) async => {
                  'acknowledged_event_ids': <String>[],
                  'rejected_event_ids':
                      batch.map((e) => e['client_event_id']).toList(),
                }),
        0);
    final after = await queue.pending(a);
    expect(after.length, 105);
    expect(after.take(5).map((e) => e.clientEventId), ids.skip(100));
  });
}
