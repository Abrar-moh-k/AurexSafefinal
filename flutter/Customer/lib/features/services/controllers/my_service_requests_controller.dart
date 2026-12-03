import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/service_request_list_item_model.dart';
import '../services/service_service.dart';

enum MyServiceRequestsStatus { initial, loading, ready, error }

class MyServiceRequestsController extends ChangeNotifier {
  MyServiceRequestsController({ServiceService? service}) : _service = service ?? ServiceService();
  final ServiceService _service;
  MyServiceRequestsStatus status = MyServiceRequestsStatus.initial;
  List<ServiceRequestListItemModel> requests = [];
  String? selectedStatus;
  String? errorMessage;
  bool get isLoading => status == MyServiceRequestsStatus.loading;

  Future<void> load({String? filter}) async {
    selectedStatus = filter;
    status = MyServiceRequestsStatus.loading;
    errorMessage = null;
    notifyListeners();
    try {
      requests = await _service.fetchRequests(status: filter);
      status = MyServiceRequestsStatus.ready;
    } on ApiException catch (error) {
      status = MyServiceRequestsStatus.error;
      errorMessage = error.message;
    } catch (_) {
      status = MyServiceRequestsStatus.error;
      errorMessage = 'تعذر تحميل طلبات الخدمات.';
    }
    notifyListeners();
  }
}
