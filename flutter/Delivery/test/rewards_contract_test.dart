import 'package:aurexsafe_delivery/core/theme/app_theme.dart';
import 'package:aurexsafe_delivery/features/rewards/screens/rewards_screen.dart';
import 'package:aurexsafe_delivery/models/delivery_ops_models.dart';
import 'package:aurexsafe_delivery/services/delivery_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class SyntheticRewardsService extends DeliveryService {
  @override
  Future<DeliveryRewardsSummary> rewards() async =>
      DeliveryRewardsSummary.fromJson({
        'active': [
          {
            'id': 7,
            'title': 'حملة اختبار فعلية',
            'amount': 20,
            'progress': 1,
            'target': 5,
            'status': 'pending'
          },
        ],
        'history': [],
        'total_earned': 0,
      });
}

void main() {
  testWidgets(
      'shows actual campaigns without inventing driver points or a tier',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AurexDeliveryTheme.light(),
      home: Directionality(
          textDirection: TextDirection.rtl,
          child: DeliveryRewardsScreen(service: SyntheticRewardsService())),
    ));
    await tester.pumpAndSettle();
    expect(find.text('النقاط والمستويات غير متاحة حالياً'), findsOneWidget);
    expect(find.text('حملة اختبار فعلية'), findsOneWidget);
    expect(find.textContaining('برونزي'), findsNothing);
    expect(find.textContaining('0 نقطة'), findsNothing);
  });
}
