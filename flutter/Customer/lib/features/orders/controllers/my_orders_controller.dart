import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/order_list_item_model.dart';
import '../services/order_service.dart';

enum MyOrdersStatus { initial, loading, ready, error }

class MyOrdersController extends ChangeNotifier {
  MyOrdersController({OrderService? service}) : _service = service ?? OrderService();
  final OrderService _service;
  MyOrdersStatus status = MyOrdersStatus.initial;
  List<OrderListItemModel> orders = [];
  String? selectedStatus;
  String? errorMessage;

  bool get isLoading => status == MyOrdersStatus.loading;

  Future<void> load({String? filter}) async {
    selectedStatus = filter;
    status = MyOrdersStatus.loading;
    errorMessage = null;
    notifyListeners();
    try {
      orders = await _service.fetchOrders(status: filter);
      status = MyOrdersStatus.ready;
    } on ApiException catch (error) {
      status = MyOrdersStatus.error;
      errorMessage = error.message;
    } catch (_) {
      status = MyOrdersStatus.error;
      errorMessage = 'تعذر تحميل الطلبات.';
    }
    notifyListeners();
  }
}
