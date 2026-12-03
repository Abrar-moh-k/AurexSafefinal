import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../models/service_model.dart';
import '../models/service_request_model.dart';
import '../services/service_service.dart';

enum RequestServiceStatus { initial, loading, ready, submitting, success, error }

class RequestServiceController extends ChangeNotifier {
  RequestServiceController({required this.serviceId, ServiceService? service}) : _service = service ?? ServiceService();

  final int serviceId;
  final ServiceService _service;

  RequestServiceStatus status = RequestServiceStatus.initial;
  ServiceModel? serviceDetails;
  ServiceRequestModel? createdRequest;
  String? selectedTimeSlot;
  DateTime? selectedDate;
  String? errorMessage;

  final detailsController = TextEditingController();

  bool get isLoading => status == RequestServiceStatus.loading;
  bool get isSubmitting => status == RequestServiceStatus.submitting;
  bool get canSubmit => detailsController.text.trim().length >= 10 && !isSubmitting;

  Future<void> load() async {
    if (isLoading) return;
    status = RequestServiceStatus.loading;
    errorMessage = null;
    notifyListeners();
    try {
      serviceDetails = await _service.fetchService(serviceId);
      status = RequestServiceStatus.ready;
    } on ApiException catch (error) {
      status = RequestServiceStatus.error;
      errorMessage = error.message;
    } catch (_) {
      status = RequestServiceStatus.error;
      errorMessage = 'تعذر تحميل بيانات الخدمة.';
    }
    notifyListeners();
  }

  void setDate(DateTime date) {
    selectedDate = date;
    notifyListeners();
  }

  void setTimeSlot(String? slot) {
    selectedTimeSlot = slot;
    notifyListeners();
  }

  Future<ServiceRequestModel?> submit() async {
    if (!canSubmit) {
      errorMessage = 'اكتب تفاصيل كافية عن الخدمة المطلوبة قبل الإرسال.';
      notifyListeners();
      return null;
    }
    status = RequestServiceStatus.submitting;
    errorMessage = null;
    notifyListeners();
    try {
      createdRequest = await _service.createRequest(
        serviceId: serviceId,
        requestDetails: detailsController.text,
        scheduledDate: selectedDate == null ? null : _dateValue(selectedDate!),
        scheduledTime: selectedTimeSlot,
      );
      status = RequestServiceStatus.success;
      notifyListeners();
      return createdRequest;
    } on ApiException catch (error) {
      status = RequestServiceStatus.error;
      errorMessage = error.message;
    } catch (_) {
      status = RequestServiceStatus.error;
      errorMessage = 'تعذر إرسال طلب الخدمة.';
    }
    notifyListeners();
    return null;
  }

  @override
  void dispose() {
    detailsController.dispose();
    super.dispose();
  }
}

String _dateValue(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}
