import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/admin_system_models.dart';
import '../services/admin_system_services.dart';

enum AdminSystemState { idle, loading, ready, error }

class AdminNotificationsController extends ChangeNotifier {
  AdminNotificationsController({AdminNotificationsService? service}) : _service = service ?? AdminNotificationsService();
  final AdminNotificationsService _service;
  AdminSystemState state = AdminSystemState.idle;
  AdminNotificationsPage? pageData;
  String search = '';
  bool unreadOnly = false;
  String? errorMessage;
  int currentPage = 1;
  Future<void> load({int page = 1}) async { currentPage = page; state = AdminSystemState.loading; errorMessage = null; notifyListeners(); try { pageData = await _service.fetch(search: search, unreadOnly: unreadOnly, page: page); state = AdminSystemState.ready; } on ApiException catch (error) { errorMessage = error.message; state = AdminSystemState.error; } catch (_) { errorMessage = 'تعذر تحميل الإشعارات.'; state = AdminSystemState.error; } notifyListeners(); }
  Future<void> read(int id) async { try { await _service.read(id); await load(page: currentPage); } on ApiException catch (error) { errorMessage = error.message; notifyListeners(); } }
  Future<void> readAll() async { try { await _service.readAll(); await load(page: currentPage); } on ApiException catch (error) { errorMessage = error.message; notifyListeners(); } }
}

class AdminReportsController extends ChangeNotifier {
  AdminReportsController({AdminReportsService? service}) : _service = service ?? AdminReportsService();
  final AdminReportsService _service;
  AdminSystemState state = AdminSystemState.idle;
  AdminReportData? data;
  String period = 'month';
  String? errorMessage;
  Future<void> load() async { state = AdminSystemState.loading; errorMessage = null; notifyListeners(); try { data = await _service.fetch(period: period); state = AdminSystemState.ready; } on ApiException catch (error) { errorMessage = error.message; state = AdminSystemState.error; } catch (_) { errorMessage = 'تعذر تحميل التقارير.'; state = AdminSystemState.error; } notifyListeners(); }
}

class AdminSettingsController extends ChangeNotifier {
  AdminSettingsController({AdminSettingsService? service}) : _service = service ?? AdminSettingsService();
  final AdminSettingsService _service;
  AdminSystemState state = AdminSystemState.idle;
  AdminSettingsData? data;
  String? errorMessage;
  Future<void> load() async { state = AdminSystemState.loading; errorMessage = null; notifyListeners(); try { data = await _service.fetch(); state = AdminSystemState.ready; } on ApiException catch (error) { errorMessage = error.message; state = AdminSystemState.error; } catch (_) { errorMessage = 'تعذر تحميل إعدادات النظام.'; state = AdminSystemState.error; } notifyListeners(); }
  Future<void> update(Map<String, dynamic> settings) async { try { data = await _service.update(settings); notifyListeners(); } on ApiException catch (error) { errorMessage = error.message; notifyListeners(); } }
}

class AdminRolesController extends ChangeNotifier {
  AdminRolesController({AdminRolesService? service}) : _service = service ?? AdminRolesService();
  final AdminRolesService _service;
  AdminSystemState state = AdminSystemState.idle;
  AdminRolesData? data;
  String? errorMessage;
  Future<void> load() async { state = AdminSystemState.loading; errorMessage = null; notifyListeners(); try { data = await _service.fetch(); state = AdminSystemState.ready; } on ApiException catch (error) { errorMessage = error.message; state = AdminSystemState.error; } catch (_) { errorMessage = 'تعذر تحميل الأدوار والصلاحيات.'; state = AdminSystemState.error; } notifyListeners(); }
  Future<void> updatePermissions(int roleId, List<int> ids) async { try { await _service.updatePermissions(roleId, ids); await load(); } on ApiException catch (error) { errorMessage = error.message; notifyListeners(); } }
}

class AdminProfileController extends ChangeNotifier {
  AdminProfileController({AdminProfileService? service}) : _service = service ?? AdminProfileService();
  final AdminProfileService _service;
  AdminSystemState state = AdminSystemState.idle;
  Map<String, dynamic>? user;
  String? errorMessage;
  Future<void> load() async { state = AdminSystemState.loading; errorMessage = null; notifyListeners(); try { user = await _service.fetch(); state = AdminSystemState.ready; } on ApiException catch (error) { errorMessage = error.message; state = AdminSystemState.error; } catch (_) { errorMessage = 'تعذر تحميل الملف الشخصي.'; state = AdminSystemState.error; } notifyListeners(); }
  Future<void> update(Map<String, dynamic> body) async { try { user = await _service.update(body); notifyListeners(); } on ApiException catch (error) { errorMessage = error.message; notifyListeners(); } }
  Future<void> changePassword({required String current, required String next, required String confirmation}) async { try { await _service.changePassword(currentPassword: current, newPassword: next, confirmation: confirmation); } on ApiException catch (error) { errorMessage = error.message; notifyListeners(); } }
}
