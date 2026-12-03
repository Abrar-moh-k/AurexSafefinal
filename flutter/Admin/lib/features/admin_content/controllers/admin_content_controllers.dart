import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../services/admin_content_services.dart';

enum AdminContentState { idle, loading, ready, error }

class AdminCouponsController extends ChangeNotifier {
  AdminCouponsController({AdminContentService? service}) : _service = service ?? AdminContentService();
  final AdminContentService _service;
  AdminContentState state = AdminContentState.idle;
  AdminCouponPage? pageData;
  String search = '';
  String? status;
  String? errorMessage;
  Future<void> load({int page = 1}) async {
    state = AdminContentState.loading;
    errorMessage = null;
    notifyListeners();
    try {
      pageData = await _service.coupons(search: search, status: status, page: page);
      state = AdminContentState.ready;
    } on ApiException catch (e) {
      errorMessage = e.message;
      state = AdminContentState.error;
    } catch (_) {
      errorMessage = 'تعذر تحميل الكوبونات.';
      state = AdminContentState.error;
    }
    notifyListeners();
  }

  Future<void> create(Map<String, dynamic> body) async {
    await _service.createCoupon(body);
    await load();
  }

  Future<void> update(int id, Map<String, dynamic> body) async {
    await _service.updateCoupon(id, body);
    await load();
  }
}

class AdminBannersController extends ChangeNotifier {
  AdminBannersController({AdminContentService? service}) : _service = service ?? AdminContentService();
  final AdminContentService _service;
  AdminContentState state = AdminContentState.idle;
  AdminBannerPage? pageData;
  String search = '';
  String? status;
  String? errorMessage;
  Future<void> load({int page = 1}) async {
    state = AdminContentState.loading;
    errorMessage = null;
    notifyListeners();
    try {
      pageData = await _service.banners(search: search, status: status, page: page);
      state = AdminContentState.ready;
    } on ApiException catch (e) {
      errorMessage = e.message;
      state = AdminContentState.error;
    } catch (_) {
      errorMessage = 'تعذر تحميل البانرات.';
      state = AdminContentState.error;
    }
    notifyListeners();
  }

  Future<void> create(Map<String, dynamic> body) async {
    await _service.createBanner(body);
    await load();
  }

  Future<void> update(int id, Map<String, dynamic> body) async {
    await _service.updateBanner(id, body);
    await load();
  }
}

class AdminAuditLogsController extends ChangeNotifier {
  AdminAuditLogsController({AdminContentService? service}) : _service = service ?? AdminContentService();
  final AdminContentService _service;
  AdminContentState state = AdminContentState.idle;
  AdminAuditPage? pageData;
  String search = '';
  String? errorMessage;
  Future<void> load({int page = 1}) async {
    state = AdminContentState.loading;
    errorMessage = null;
    notifyListeners();
    try {
      pageData = await _service.auditLogs(search: search, page: page);
      state = AdminContentState.ready;
    } on ApiException catch (e) {
      errorMessage = e.message;
      state = AdminContentState.error;
    } catch (_) {
      errorMessage = 'تعذر تحميل سجل التدقيق.';
      state = AdminContentState.error;
    }
    notifyListeners();
  }
}
