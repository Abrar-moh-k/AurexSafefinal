import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/order_model.dart';
import '../services/order_service.dart';

enum OrderTrackingStatus { initial, loading, refreshing, success, error }

class OrderTrackingController extends ChangeNotifier {
  OrderTrackingController({required this.orderId, OrderService? service}) : _service = service ?? OrderService();

  final int orderId;
  final OrderService _service;

  OrderTrackingStatus status = OrderTrackingStatus.initial;
  OrderModel? order;
  String? errorMessage;

  bool get isLoading => status == OrderTrackingStatus.loading;
  bool get isRefreshing => status == OrderTrackingStatus.refreshing;

  Future<void> load() async {
    if (isLoading) return;
    status = OrderTrackingStatus.loading;
    errorMessage = null;
    notifyListeners();
    try {
      order = await _service.fetchOrder(orderId);
      status = OrderTrackingStatus.success;
    } on ApiException catch (error) {
      status = OrderTrackingStatus.error;
      errorMessage = error.message;
    } catch (_) {
      status = OrderTrackingStatus.error;
      errorMessage = 'تعذر تحميل تفاصيل الطلب.';
    }
    notifyListeners();
  }

  Future<void> refreshStatus() async {
    if (isRefreshing || order == null) return;
    status = OrderTrackingStatus.refreshing;
    errorMessage = null;
    notifyListeners();
    try {
      final snapshot = await _service.fetchOrderStatus(orderId);
      order = order!.copyWithStatus(
        nextStatus: snapshot.status,
        nextStatusLabel: snapshot.statusLabel,
        nextUpdatedAt: snapshot.updatedAt,
      );
      status = OrderTrackingStatus.success;
    } on ApiException catch (error) {
      status = OrderTrackingStatus.success;
      errorMessage = error.message;
    } catch (_) {
      status = OrderTrackingStatus.success;
      errorMessage = 'تعذر تحديث حالة الطلب.';
    }
    notifyListeners();
  }
}
