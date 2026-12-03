import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/notification_model.dart';
import '../services/notification_service.dart';

enum NotificationStatus { initial, loading, refreshing, error }

class NotificationController extends ChangeNotifier {
  NotificationController({NotificationService? service}) : _service = service ?? NotificationService();

  final NotificationService _service;
  NotificationStatus status = NotificationStatus.initial;
  List<NotificationModel> notifications = [];
  String? errorMessage;

  int get unreadCount => notifications.where((item) => !item.isRead).length;
  bool get isLoading => status == NotificationStatus.loading;
  bool get isRefreshing => status == NotificationStatus.refreshing;

  Future<void> load() async {
    status = NotificationStatus.loading;
    errorMessage = null;
    notifyListeners();
    try {
      notifications = await _service.fetchAll();
      status = NotificationStatus.initial;
    } on ApiException catch (error) {
      status = NotificationStatus.error;
      errorMessage = error.message;
    } catch (_) {
      status = NotificationStatus.error;
      errorMessage = 'تعذر تحميل الإشعارات.';
    }
    notifyListeners();
  }

  Future<void> markRead(int id) async {
    try {
      await _service.markRead(id);
      notifications = notifications.map((item) => item.id == id ? item.markRead() : item).toList();
      notifyListeners();
    } on ApiException catch (error) {
      errorMessage = error.message;
      notifyListeners();
    }
  }

  Future<void> markAllRead() async {
    try {
      await _service.markAllRead();
      notifications = notifications.map((item) => item.markRead()).toList();
      notifyListeners();
    } on ApiException catch (error) {
      errorMessage = error.message;
      notifyListeners();
    }
  }

  Future<void> delete(int id) async {
    try {
      await _service.delete(id);
      notifications = notifications.where((item) => item.id != id).toList();
      notifyListeners();
    } on ApiException catch (error) {
      errorMessage = error.message;
      notifyListeners();
    }
  }

  Future<void> deleteAll() async {
    try {
      await _service.deleteAll();
      notifications = [];
      notifyListeners();
    } on ApiException catch (error) {
      errorMessage = error.message;
      notifyListeners();
    }
  }

  Future<void> refresh() async {
    if (isRefreshing) return;
    status = NotificationStatus.refreshing;
    notifyListeners();
    try {
      notifications = await _service.fetchAll();
      status = NotificationStatus.initial;
    } on ApiException catch (error) {
      status = NotificationStatus.initial;
      errorMessage = error.message;
    }
    notifyListeners();
  }
}
