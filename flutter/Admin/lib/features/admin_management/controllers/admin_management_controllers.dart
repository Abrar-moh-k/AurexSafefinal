import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/admin_management_models.dart';
import '../services/admin_management_services.dart';

enum AdminListState { idle, loading, loaded, error }

class AdminUsersController extends ChangeNotifier {
  AdminUsersController({AdminUsersService? service}) : _service = service ?? AdminUsersService();
  final AdminUsersService _service;
  AdminListState state = AdminListState.idle;
  AdminUsersPage? pageData;
  AdminUserModel? selected;
  String search = '';
  String? role;
  String? status;
  String? errorMessage;

  Future<void> load({int page = 1}) async {
    state = AdminListState.loading;
    errorMessage = null;
    notifyListeners();
    try {
      pageData = await _service.fetch(search: search, role: role, status: status, page: page);
      state = AdminListState.loaded;
    } on ApiException catch (error) {
      errorMessage = error.message;
      state = AdminListState.error;
    } catch (_) {
      errorMessage = 'تعذر تحميل المستخدمين.';
      state = AdminListState.error;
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
      await _service.updateStatus(id, status: nextStatus, reason: reason);
      await load(page: pageData?.meta.currentPage ?? 1);
    } on ApiException catch (error) {
      errorMessage = error.message;
      notifyListeners();
    }
  }
}

class AdminVendorsController extends ChangeNotifier {
  AdminVendorsController({AdminVendorsService? service}) : _service = service ?? AdminVendorsService();
  final AdminVendorsService _service;
  AdminListState state = AdminListState.idle;
  AdminVendorsPage? pageData;
  AdminVendorModel? selected;
  String search = '';
  String? status;
  String? errorMessage;

  Future<void> load({int page = 1}) async {
    state = AdminListState.loading;
    errorMessage = null;
    notifyListeners();
    try {
      pageData = await _service.fetch(search: search, status: status, page: page);
      state = AdminListState.loaded;
    } on ApiException catch (error) {
      errorMessage = error.message;
      state = AdminListState.error;
    } catch (_) {
      errorMessage = 'تعذر تحميل التجار.';
      state = AdminListState.error;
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

  Future<void> action(int id, String action, {String? reason}) async {
    try {
      await _service.action(id, action, reason: reason);
      await load(page: pageData?.meta.currentPage ?? 1);
      if (selected?.id == id) {
        selected = await _service.show(id);
        notifyListeners();
      }
    } on ApiException catch (error) {
      errorMessage = error.message;
      notifyListeners();
    }
  }

  Future<void> markUnderReview(int id) async {
    selected = await _service.markUnderReview(id);
    await load(page: pageData?.meta.currentPage ?? 1);
  }

  Future<void> requestAdditionalInfo(int id, String notes) async {
    selected = await _service.requestAdditionalInfo(id, notes);
    await load(page: pageData?.meta.currentPage ?? 1);
  }

  Future<void> reviewDocument(int vendorId, int docId, {required String status, String? reason}) async {
    selected = await _service.reviewDocument(vendorId, docId, status: status, reason: reason);
    notifyListeners();
  }

  Future<void> reviewBank(int vendorId, int bankId, {required String status, String? reason}) async {
    selected = await _service.reviewBankAccount(vendorId, bankId, status: status, reason: reason);
    notifyListeners();
  }
}
