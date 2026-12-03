import 'package:aurexsafe_delivery/core/theme/app_theme.dart';
import 'package:aurexsafe_delivery/features/tracking/screens/delivery_map_screen.dart';
import 'package:aurexsafe_delivery/models/delivery_model.dart';
import 'package:aurexsafe_delivery/services/delivery_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _LocalTiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(TileProvider.transparentImage);
}

class _NoNetworkService extends DeliveryService {
  @override
  Future<int?> verifiedLocationUserId() async => null;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
      'missing destination never becomes a marker or external navigation target',
      (tester) async {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final delivery = DeliveryModel.fromJson({
      'id': 7,
      'order_id': 9,
      'status': 'assigned',
      'order_number': 'TEST',
      'pickup_latitude': 15.1,
      'pickup_longitude': 44.1
    });
    await tester.pumpWidget(MaterialApp(
        theme: AurexDeliveryTheme.light(),
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: DeliveryMapScreen(
                service: _NoNetworkService(),
                delivery: delivery,
                tileProvider: _LocalTiles()))));
    await tester.pumpAndSettle();
    expect(find.text('إحداثيات وجهة التسليم غير متاحة؛ الملاحة متوقفة.'),
        findsOneWidget);
    expect(find.byIcon(Icons.location_on_rounded), findsNothing);
    final navigation = tester
        .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'ملاحة'));
    expect(navigation.onPressed, isNull);
    expect(find.textContaining('كم خط مستقيم'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('out-of-range destination cannot start navigation',
      (tester) async {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final delivery = DeliveryModel.fromJson({
      'id': 9,
      'order_id': 11,
      'status': 'assigned',
      'order_number': 'TEST',
      'pickup_latitude': 15.1,
      'pickup_longitude': 44.1,
      'delivery_latitude': 91.0,
      'delivery_longitude': 44.2
    });
    await tester.pumpWidget(MaterialApp(
        theme: AurexDeliveryTheme.light(),
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: DeliveryMapScreen(
                service: _NoNetworkService(),
                delivery: delivery,
                tileProvider: _LocalTiles()))));
    await tester.pumpAndSettle();
    expect(find.text('إحداثيات وجهة التسليم غير متاحة؛ الملاحة متوقفة.'),
        findsOneWidget);
    expect(find.byIcon(Icons.location_on_rounded), findsNothing);
    final navigation = tester
        .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'ملاحة'));
    expect(navigation.onPressed, isNull);
    expect(find.textContaining('كم خط مستقيم'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('known coordinates show a straight-line estimate, not a road ETA',
      (tester) async {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final delivery = DeliveryModel.fromJson({
      'id': 8,
      'order_id': 10,
      'status': 'assigned',
      'order_number': 'TEST',
      'pickup_latitude': 15.1,
      'pickup_longitude': 44.1,
      'delivery_latitude': 15.3,
      'delivery_longitude': 44.2
    });
    await tester.pumpWidget(MaterialApp(
        theme: AurexDeliveryTheme.light(),
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: DeliveryMapScreen(
                service: _NoNetworkService(),
                delivery: delivery,
                tileProvider: _LocalTiles()))));
    await tester.pumpAndSettle();
    expect(find.text('الخط المباشر تقريبي، وليس مسار الطرق الفعلي.'),
        findsOneWidget);
    expect(find.textContaining('كم خط مستقيم'), findsOneWidget);
    expect(find.byIcon(Icons.location_on_rounded), findsOneWidget);
    final navigation = tester
        .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'ملاحة'));
    expect(navigation.onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });
}
