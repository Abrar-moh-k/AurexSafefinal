import 'package:aurexsafe_delivery/core/navigation/route_provider.dart';
import 'package:aurexsafe_delivery/core/sync/offline_sync_queue.dart';
import 'package:aurexsafe_delivery/models/delivery_model.dart';
import 'package:aurexsafe_delivery/models/delivery_ops_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

class _MemoryLocationStore implements LocationQueueStore {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String? value) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DeliveryModel & DeliveryDashboard JSON parsing', () {
    test('parses nested order, status_logs, proof, and COD metadata cleanly',
        () {
      final model = DeliveryModel.fromJson({
        'id': 42,
        'order_id': 108,
        'status': 'arrived',
        'delivery_fee': 35.5,
        'distance_km': 4.8,
        'estimated_minutes': 14,
        'items_count': 3,
        'delivery_address': {
          'city': 'صنعاء',
          'area': 'حدة',
          'street': 'شارع الخمسين'
        },
        'order': {
          'id': 108,
          'order_number': 'ORD-2026-108',
          'payment_method': 'cash_on_delivery',
          'total': 240.0,
          'customer': {'name': 'سعيد علي', 'phone': '777001122'},
        },
        'status_logs': [
          {
            'id': 1,
            'from_status': 'assigned',
            'to_status': 'accepted',
            'created_at': '2026-11-22T10:00:00Z'
          },
          {
            'id': 2,
            'from_status': 'out_for_delivery',
            'to_status': 'arrived',
            'created_at': '2026-11-22T10:25:00Z'
          },
        ],
        'proof': {'recipient_name': 'سعيد علي', 'notes': 'عند البوابة'},
      });

      expect(model.id, 42);
      expect(model.orderNumber, 'ORD-2026-108');
      expect(model.isCashOnDelivery, isTrue);
      expect(model.orderTotal, 240.0);
      expect(model.deliveryFee, 35.5);
      expect(model.statusLogs.length, 2);
      expect(model.proof?.recipientName, 'سعيد علي');
      expect(model.deliveryAddress, contains('صنعاء'));
    });

    test('parses DeliveryDashboard KPIs and active task', () {
      final dash = DeliveryDashboard.fromJson({
        'assigned': 2,
        'completed': 15,
        'failed': 1,
        'earnings': 520.0,
        'today_earnings': 95.0,
        'available_balance': 310.0,
        'on_time_rate': 96.5,
        'rating_average': 4.8,
        'ratings_count': 12,
        'unread_notifications': 3,
        'is_available': true,
        'documents_eligible': true,
      });

      expect(dash.assigned, 2);
      expect(dash.completed, 15);
      expect(dash.todayEarnings, 95.0);
      expect(dash.availableBalance, 310.0);
      expect(dash.unreadNotifications, 3);
      expect(dash.isAvailable, isTrue);
    });

    test('parses EarningsSummary and DeliveryRewardsSummary defensively', () {
      final summary = EarningsSummary.fromJson({
        'today': 50,
        'week': 220,
        'month': 900,
        'year': 4200,
        'pending': 180,
        'paid': 720,
        'bonuses': 60,
        'deductions': 10,
        'available_balance': 180,
        'payout_min': 20,
      });
      expect(summary.year, 4200);
      expect(summary.bonuses, 60);
      expect(summary.availableBalance, 180);

      final rewards = DeliveryRewardsSummary.fromJson({
        'points': 120,
        'tier': 'silver',
        'tier_label': 'فضي',
        'next_tier': 'gold',
        'next_tier_points': 250,
        'progress_percent': 48,
        'cash_bonus_total': 75.0,
        'challenges': [
          {
            'title': 'تحدي الأسبوع',
            'current': 6,
            'target': 10,
            'reward_points': 50
          },
        ],
        'history': [],
      });
      expect(rewards.points, 120);
      expect(rewards.tierLabel, 'فضي');
      expect(rewards.totalEarned, 75.0);
      expect(rewards.challenges.length, 1);

      final currentApi = DeliveryRewardsSummary.fromJson({
        'active': [
          {
            'id': 7,
            'title': 'حملة حقيقية',
            'amount': 20,
            'progress': 1,
            'target': 5,
            'status': 'pending'
          }
        ],
        'history': [],
        'total_earned': 0,
      });
      expect(currentApi.points, isNull);
      expect(currentApi.tier, isNull);
      expect(currentApi.tierLabel, isNull);
      expect(currentApi.active.single.title, 'حملة حقيقية');

      final held = EarningsSummary.fromJson({
        'available_balance': 0,
        'cod_earnings_held': 36,
        'pending_payment_earnings': 18,
        'cash_collected': null,
        'reconciliation_required': true,
        'campaign_rewards_withdrawable': false,
      });
      expect(held.codEarningsHeld, 36);
      expect(held.cashCollected, isNull);
      expect(held.pendingPaymentEarnings, 18);
      expect(held.reconciliationRequired, isTrue);
      expect(held.campaignRewardsWithdrawable, isFalse);
    });
  });

  group('HaversineRouteProvider & ExternalNavigationLinks', () {
    test('computes realistic distance and ETA between two Sanaa coordinates',
        () async {
      const provider = HaversineRouteProvider();
      final estimate = await provider.estimateRoute(
        origin: const LatLng(15.3520, 44.2070),
        destination: const LatLng(15.3694, 44.1910),
      );
      expect(estimate.distanceKm, greaterThan(2.0));
      expect(estimate.distanceKm, lessThan(4.0));
      expect(estimate.estimatedMinutes, greaterThanOrEqualTo(2));
      expect(estimate.polyline.length, 2);
    });

    test('builds valid external navigation URLs without secret API keys', () {
      final url =
          ExternalNavigationLinks.googleMapsDirections(15.3694, 44.1910);
      expect(url, contains('15.3694,44.191'));
      expect(url, isNot(contains('key=')));
    });
  });

  group('OfflineLocationSyncQueue', () {
    test('enqueues GPS points with unique client_event_id and flushes cleanly',
        () async {
      final queue = OfflineLocationSyncQueue(store: _MemoryLocationStore());
      final scope =
          LocationQueueScope(apiBaseUrl: 'https://example.test/api', userId: 1);
      await queue.enqueue(scope,
          deliveryId: 9, latitude: 15.35, longitude: 44.20, accuracy: 5.0);
      await queue.enqueue(scope,
          deliveryId: 9, latitude: 15.36, longitude: 44.21, accuracy: 6.0);

      final pending = await queue.pending(scope);
      expect(pending.length, 2);
      expect(pending[0].clientEventId, isNot(equals(pending[1].clientEventId)));

      List<Map<String, dynamic>>? uploadedBatch;
      final flushed = await queue.flush(scope, (batch) async {
        uploadedBatch = batch;
        return {
          'acknowledged_event_ids':
              batch.map((e) => e['client_event_id']).toList(),
          'rejected_event_ids': []
        };
      });
      expect(flushed, 2);
      expect(uploadedBatch?.length, 2);
      expect((await queue.pending(scope)), isEmpty);
    });
  });
}
