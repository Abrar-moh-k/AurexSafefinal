import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/admin_order_models.dart';
import '../services/admin_order_services.dart';

enum AdminOrderState { idle, loading, ready, error }

class AdminOrdersController extends ChangeNotifier {
  AdminOrdersController({AdminOrdersService? service}) : _service = service ?? AdminOrdersService();
  final AdminOrdersService _service;
  AdminOrderState state = AdminOrderState.idle;
  AdminOrdersPage? pageData;
  AdminOrder? selected;
  String search = '';
  String? status;
  String? paymentStatus;
  String? errorMessage;
  int currentPage = 1;

  Future<void> load({int page = 1}) async {
    currentPage = page;
    state = AdminOrderState.loading;
    errorMessage = null;
    notifyListeners();
    try {
      pageData = await _service.fetch(search: search, status: status, paymentStatus: paymentStatus, page: page);
      state = AdminOrderState.ready;
    } on ApiException catch (error) {
      errorMessage = error.message;
      state = AdminOrderState.error;
    } catch (_) {
      errorMessage = 'تعذر تحميل طلبات المنتجات.';
      state = AdminOrderState.error;
    }
    notifyListeners();
  }

  Future<void> open(int id) async {
    try {
      selected = await _service.show(id);
      notifyListeners();
    } on ApiException catch (error) {
      errorMessage = error.message;
      notifyListeners();
    }
  }

  Future<void> updateStatus(int id, String nextStatus, {String? reason}) async {
    try {
      await _service.updateStatus(id, nextStatus, reason: reason);
      await load(page: currentPage);
    } on ApiException catch (error) {
      errorMessage = error.message;
      notifyListeners();
    }
  }
}

class AdminServiceRequestsController extends ChangeNotifier {
  AdminServiceRequestsController({AdminServiceRequestsService? service}) : _service = service ?? AdminServiceRequestsService();
  final AdminServiceRequestsService _service;
  AdminOrderState state = AdminOrderState.idle;
  AdminServiceRequestsPage? pageData;
  AdminServiceRequest? selected;
  String search = '';
  String? status;
  String? errorMessage;
  int currentPage = 1;

  Future<void> load({int page = 1}) async {
    currentPage = page;
    state = AdminOrderState.loading;
    errorMessage = null;
    notifyListeners();
    try {
      pageData = await _service.fetch(search: search, status: status, page: page);
      state = AdminOrderState.ready;
    } on ApiException catch (error) {
      errorMessage = error.message;
      state = AdminOrderState.error;
    } catch (_) {
      errorMessage = 'تعذر تحميل طلبات الخدمات.';
      state = AdminOrderState.error;
    }
    notifyListeners();
  }

  Future<void> open(int id) async {
    try {
      selected = await _service.show(id);
      notifyListeners();
    } on ApiException catch (error) {
      errorMessage = error.message;
      notifyListeners();
    }
  }

  Future<void> updateStatus(int id, String nextStatus, {String? reason}) async {
    try {
      await _service.updateStatus(id, nextStatus, reason: reason);
      await load(page: currentPage);
    } on ApiException catch (error) {
      errorMessage = error.message;
      notifyListeners();
    }
  }
}
