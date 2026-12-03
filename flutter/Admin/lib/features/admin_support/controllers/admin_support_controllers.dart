import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/admin_support_models.dart';
import '../services/admin_support_services.dart';

enum AdminSupportState { idle, loading, ready, error }

class AdminComplaintsController extends ChangeNotifier {
  AdminComplaintsController({AdminComplaintsService? service}) : _service = service ?? AdminComplaintsService();
  final AdminComplaintsService _service;
  AdminSupportState state = AdminSupportState.idle;
  AdminComplaintsPage? pageData;
  AdminComplaint? selected;
  String search = '';
  String? status;
  String? complaintType;
  String? errorMessage;
  int currentPage = 1;

  Future<void> load({int page = 1}) async {
    currentPage = page;
    state = AdminSupportState.loading;
    errorMessage = null;
    notifyListeners();
    try {
      pageData = await _service.fetch(search: search, status: status, complaintType: complaintType, page: page);
      state = AdminSupportState.ready;
    } on ApiException catch (error) {
      errorMessage = error.message;
      state = AdminSupportState.error;
    } catch (_) {
      errorMessage = 'تعذر تحميل الشكاوى.';
      state = AdminSupportState.error;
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

  Future<void> updateStatus(int id, String nextStatus, {String? resolution}) async {
    try {
      await _service.updateStatus(id, nextStatus, resolution: resolution);
      await load(page: currentPage);
    } on ApiException catch (error) {
      errorMessage = error.message;
      notifyListeners();
    }
  }
}

class AdminChatController extends ChangeNotifier {
  AdminChatController({AdminChatService? service}) : _service = service ?? AdminChatService();
  final AdminChatService _service;
  AdminSupportState state = AdminSupportState.idle;
  AdminChatPage? pageData;
  AdminChatThread? selected;
  String search = '';
  bool unreadOnly = false;
  String? errorMessage;
  int currentPage = 1;

  Future<void> load({int page = 1}) async {
    currentPage = page;
    state = AdminSupportState.loading;
    errorMessage = null;
    notifyListeners();
    try {
      pageData = await _service.fetch(search: search, unreadOnly: unreadOnly, page: page);
      state = AdminSupportState.ready;
    } on ApiException catch (error) {
      errorMessage = error.message;
      state = AdminSupportState.error;
    } catch (_) {
      errorMessage = 'تعذر تحميل المحادثات.';
      state = AdminSupportState.error;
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
}
