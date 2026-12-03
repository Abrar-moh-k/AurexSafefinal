import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../models/admin_dashboard_model.dart';
import '../services/admin_dashboard_service.dart';

enum DashboardStatus { idle, loading, loaded, error }

class AdminDashboardController extends ChangeNotifier {
  AdminDashboardController({AdminDashboardService? service}) : _service = service ?? AdminDashboardService();
  final AdminDashboardService _service;
  DashboardStatus status = DashboardStatus.idle;
  AdminDashboardModel? dashboard;
  String period = 'month';
  DateTimeRange? customRange;
  String? errorMessage;

  bool get isLoading => status == DashboardStatus.loading;

  Future<void> load({String? selectedPeriod, DateTimeRange? selectedRange}) async {
    if (selectedPeriod != null) period = selectedPeriod;
    if (selectedRange != null) customRange = selectedRange;
    status = DashboardStatus.loading;
    errorMessage = null;
    notifyListeners();
    try {
      dashboard = await _service.fetch(period: period, dateFrom: customRange?.start, dateTo: customRange?.end);
      status = DashboardStatus.loaded;
    } on ApiException catch (error) {
      errorMessage = error.message;
      status = DashboardStatus.error;
    } catch (_) {
      errorMessage = 'تعذر تحميل بيانات لوحة التحكم.';
      status = DashboardStatus.error;
    }
    notifyListeners();
  }
}
