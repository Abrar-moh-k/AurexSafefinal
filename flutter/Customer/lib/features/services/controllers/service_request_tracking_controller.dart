import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/service_request_model.dart';
import '../services/service_service.dart';

enum ServiceRequestTrackingStatus { initial, loading, refreshing, confirming, success, error }

class ServiceRequestTrackingController extends ChangeNotifier {
  ServiceRequestTrackingController({required this.requestId, ServiceService? service}) : _service = service ?? ServiceService();

  final int requestId;
  final ServiceService _service;

  ServiceRequestTrackingStatus status = ServiceRequestTrackingStatus.initial;
  ServiceRequestModel? request;
  String? errorMessage;

  bool get isLoading => status == ServiceRequestTrackingStatus.loading;
  bool get isRefreshing => status == ServiceRequestTrackingStatus.refreshing;
  bool get isConfirming => status == ServiceRequestTrackingStatus.confirming;

  Future<void> load() async {
    if (isLoading) return;
    status = ServiceRequestTrackingStatus.loading;
    errorMessage = null;
    notifyListeners();
    try {
      request = await _service.fetchRequest(requestId);
      status = ServiceRequestTrackingStatus.success;
    } on ApiException catch (error) {
      status = ServiceRequestTrackingStatus.error;
      errorMessage = error.message;
    } catch (_) {
      status = ServiceRequestTrackingStatus.error;
      errorMessage = 'تعذر تحميل طلب الخدمة.';
    }
    notifyListeners();
  }

  Future<void> refreshStatus() async {
    if (isRefreshing || request == null) return;
    status = ServiceRequestTrackingStatus.refreshing;
    errorMessage = null;
    notifyListeners();
    try {
      final snapshot = await _service.fetchRequestStatus(requestId);
      request = request!.withStatus(
        nextStatus: snapshot.status,
        nextLabel: snapshot.statusLabel,
        confirmation: snapshot.receivedConfirmation,
      );
      status = ServiceRequestTrackingStatus.success;
    } on ApiException catch (error) {
      status = ServiceRequestTrackingStatus.success;
      errorMessage = error.message;
    } catch (_) {
      status = ServiceRequestTrackingStatus.success;
      errorMessage = 'تعذر تحديث حالة طلب الخدمة.';
    }
    notifyListeners();
  }

  Future<bool> confirmReceipt() async {
    if (request == null || !request!.canConfirmReceipt || isConfirming) return false;
    status = ServiceRequestTrackingStatus.confirming;
    errorMessage = null;
    notifyListeners();
    try {
      request = await _service.confirmRequest(requestId);
      status = ServiceRequestTrackingStatus.success;
      notifyListeners();
      return true;
    } on ApiException catch (error) {
      status = ServiceRequestTrackingStatus.success;
      errorMessage = error.message;
    } catch (_) {
      status = ServiceRequestTrackingStatus.success;
      errorMessage = 'تعذر تأكيد استلام الخدمة.';
    }
    notifyListeners();
    return false;
  }
}
