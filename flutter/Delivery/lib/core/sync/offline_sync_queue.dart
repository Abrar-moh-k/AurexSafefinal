import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A queue is isolated by the verified user and API environment. The raw
/// environment is hashed before becoming a secure-storage key.
class LocationQueueScope {
  LocationQueueScope({required String apiBaseUrl, required this.userId})
      : key = _key(apiBaseUrl, userId);

  final int userId;
  final String key;

  static String _key(String base, int userId) {
    final uri = Uri.tryParse(base.trim());
    if (userId <= 0 ||
        uri == null ||
        !uri.hasScheme ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        !const {'http', 'https'}.contains(uri.scheme.toLowerCase())) {
      throw const FormatException(
          'تعذر تحديد حساب أو بيئة طابور المواقع بأمان.');
    }
    final normalized = uri
        .replace(
          scheme: uri.scheme.toLowerCase(),
          host: uri.host.toLowerCase(),
          path: uri.path.replaceFirst(RegExp(r'/+$'), ''),
        )
        .toString();
    return 'aurexsafe_gps_v2_${sha256.convert(utf8.encode('$normalized\u0000$userId'))}';
  }
}

class QueuedLocationEvent {
  const QueuedLocationEvent({
    required this.clientEventId,
    required this.deliveryId,
    required this.latitude,
    required this.longitude,
    this.accuracy,
    this.speed,
    this.heading,
    required this.recordedAt,
  });

  final String clientEventId;
  final int deliveryId;
  final double latitude;
  final double longitude;
  final double? accuracy;
  final double? speed;
  final double? heading;
  final String recordedAt;

  Map<String, dynamic> toJson() => {
        'client_event_id': clientEventId,
        'delivery_id': deliveryId,
        'latitude': latitude,
        'longitude': longitude,
        if (accuracy != null) 'accuracy': accuracy,
        if (speed != null) 'speed': speed,
        if (heading != null) 'heading': heading,
        'recorded_at': recordedAt,
      };

  factory QueuedLocationEvent.fromJson(Map<String, dynamic> json) {
    final id = json['client_event_id'];
    final delivery = json['delivery_id'];
    final lat = json['latitude'];
    final lon = json['longitude'];
    final time = json['recorded_at'];
    final accuracy = json['accuracy'];
    final speed = json['speed'];
    final heading = json['heading'];
    if (id is! String ||
        id.isEmpty ||
        id.length > 100 ||
        delivery is! int ||
        delivery <= 0 ||
        lat is! num ||
        lon is! num ||
        !lat.isFinite ||
        !lon.isFinite ||
        lat < -90 ||
        lat > 90 ||
        lon < -180 ||
        lon > 180 ||
        time is! String ||
        DateTime.tryParse(time) == null ||
        !_optionalNumber(accuracy, 100000) ||
        !_optionalNumber(speed, 300) ||
        !_optionalNumber(heading, 360)) {
      throw const FormatException(
          'طابور المواقع المحفوظ غير صالح؛ لم يتم حذفه.');
    }
    return QueuedLocationEvent(
      clientEventId: id,
      deliveryId: delivery,
      latitude: lat.toDouble(),
      longitude: lon.toDouble(),
      accuracy: (accuracy as num?)?.toDouble(),
      speed: (speed as num?)?.toDouble(),
      heading: (heading as num?)?.toDouble(),
      recordedAt: time,
    );
  }

  static bool _optionalNumber(dynamic value, num maximum) =>
      value == null ||
      (value is num && value.isFinite && value >= 0 && value <= maximum);
}

abstract class LocationQueueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String? value);
}

/// Platform secure storage is used for new points; storage failures are never
/// converted into a successful queue operation. Device backup/retention policy
/// and platform encryption still need deployment review.
class SecureLocationQueueStore implements LocationQueueStore {
  SecureLocationQueueStore({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
                aOptions: AndroidOptions(encryptedSharedPreferences: true));
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);
  @override
  Future<void> write(String key, String? value) => value == null
      ? _storage.delete(key: key)
      : _storage.write(key: key, value: value);
}

/// GPS only: never store payment/OTP actions here. Mutations are serialized
/// within this Dart isolate; upload happens outside the mutation lock, and only
/// explicit server-acknowledged event IDs are removed from the CURRENT queue.
class OfflineLocationSyncQueue {
  OfflineLocationSyncQueue({required LocationQueueStore store})
      : _store = store;
  static final instance =
      OfflineLocationSyncQueue(store: SecureLocationQueueStore());
  static const _legacyKey = 'aurexsafe_delivery_offline_gps_queue_v1';
  static const int maxQueueLength = 150;
  static final Map<String, Future<void>> _tails = {};
  static final Map<String, Future<int>> _flights = {};
  final LocationQueueStore _store;
  final Random _random = Random.secure();

  static Future<T> _locked<T>(
      String key, Future<T> Function() operation) async {
    final previous = _tails[key] ?? Future<void>.value();
    final done = Completer<void>();
    final tail = done.future;
    _tails[key] = tail;
    await previous;
    try {
      return await operation();
    } finally {
      done.complete();
      if (identical(_tails[key], tail)) _tails.remove(key);
    }
  }

  /// Unscoped v1 points cannot safely be attributed to any current user.
  /// Leave them untouched and never upload them automatically.
  Future<bool> hasLegacyData() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_legacyKey);
    return raw != null && raw.isNotEmpty && raw != '[]';
  }

  Future<List<QueuedLocationEvent>> _load(LocationQueueScope scope) async {
    final raw = await _store.read(scope.key);
    if (raw == null) return [];
    final decoded = jsonDecode(raw);
    if (decoded is! List) {
      throw const FormatException(
          'طابور المواقع المحفوظ غير صالح؛ لم يتم حذفه.');
    }
    final events = <QueuedLocationEvent>[];
    final ids = <String>{};
    for (final value in decoded) {
      if (value is! Map) {
        throw const FormatException(
            'طابور المواقع المحفوظ غير صالح؛ لم يتم حذفه.');
      }
      final event =
          QueuedLocationEvent.fromJson(Map<String, dynamic>.from(value));
      if (!ids.add(event.clientEventId)) {
        throw const FormatException('تكرار في طابور المواقع؛ لم يتم حذفه.');
      }
      events.add(event);
    }
    return events;
  }

  Future<void> _save(
      LocationQueueScope scope, List<QueuedLocationEvent> items) async {
    final raw = items.isEmpty
        ? null
        : jsonEncode(items.map((e) => e.toJson()).toList());
    await _store.write(scope.key, raw);
    if (await _store.read(scope.key) != raw) {
      throw StateError('تعذر تأكيد حفظ طابور المواقع.');
    }
  }

  Future<List<QueuedLocationEvent>> pending(LocationQueueScope scope) =>
      _locked(scope.key, () async => List.unmodifiable(await _load(scope)));

  Future<int> enqueue(
    LocationQueueScope scope, {
    required int deliveryId,
    required double latitude,
    required double longitude,
    double? accuracy,
    double? speed,
    double? heading,
  }) =>
      _locked(scope.key, () async {
        final list = await _load(scope);
        if (list.length >= maxQueueLength) {
          throw StateError(
              'طابور المواقع ممتلئ؛ لم تُحفظ النقطة الجديدة. زامن النقاط أو تواصل مع الدعم.');
        }
        final suffix = List.generate(16,
                (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'))
            .join();
        final event = QueuedLocationEvent.fromJson(QueuedLocationEvent(
          clientEventId: 'gps-$suffix',
          deliveryId: deliveryId,
          latitude: latitude,
          longitude: longitude,
          accuracy: accuracy,
          speed: speed,
          heading: heading,
          recordedAt: DateTime.now().toUtc().toIso8601String(),
        ).toJson());
        if (list.any((entry) => entry.clientEventId == event.clientEventId)) {
          throw StateError('تعذر إنشاء معرف فريد لنقطة الموقع.');
        }
        list.add(event);
        await _save(scope, list);
        return list.length;
      });

  Future<int> flush(
      LocationQueueScope scope,
      Future<Map<String, dynamic>> Function(List<Map<String, dynamic>> batch)
          uploader) {
    final active = _flights[scope.key];
    if (active != null) return active;
    final future = _flushOnce(scope, uploader);
    _flights[scope.key] = future;
    return future.whenComplete(() {
      if (identical(_flights[scope.key], future)) _flights.remove(scope.key);
    });
  }

  Future<int> _flushOnce(
      LocationQueueScope scope,
      Future<Map<String, dynamic>> Function(List<Map<String, dynamic>> batch)
          uploader) async {
    final batch = await _locked(
        scope.key, () async => (await _load(scope)).take(100).toList());
    if (batch.isEmpty) return 0;
    final response =
        await uploader(batch.map((event) => event.toJson()).toList());
    final ack = response['acknowledged_event_ids'];
    final rejected = response['rejected_event_ids'];
    final sent = batch.map((event) => event.clientEventId).toSet();
    if (ack is! List ||
        rejected is! List ||
        ack.any((id) => id is! String || !sent.contains(id)) ||
        rejected.any((id) => id is! String || !sent.contains(id))) {
      throw const FormatException(
          'لم يؤكد الخادم معرفات المواقع؛ بقيت النقاط محفوظة.');
    }
    final accepted = ack.cast<String>().toSet();
    if (accepted.intersection(rejected.cast<String>().toSet()).isNotEmpty) {
      throw const FormatException('تأكيد المواقع متعارض؛ بقيت النقاط محفوظة.');
    }
    return _locked(scope.key, () async {
      final current = await _load(scope);
      final before = current.length;
      current.removeWhere((event) => accepted.contains(event.clientEventId));
      // Move unacknowledged members behind unattempted points, so a rejected
      // entry cannot indefinitely prevent later events from being attempted.
      final deferred =
          current.where((event) => sent.contains(event.clientEventId)).toList();
      current.removeWhere((event) => sent.contains(event.clientEventId));
      current.addAll(deferred);
      await _save(scope, current);
      return before - current.length;
    });
  }

  /// Explicit user/support action only; never called on logout automatically.
  Future<void> clear(LocationQueueScope scope) =>
      _locked(scope.key, () => _save(scope, []));
}
