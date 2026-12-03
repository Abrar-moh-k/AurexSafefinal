import 'package:flutter/foundation.dart';

import '../../../core/localization/app_locale_controller.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme_controller.dart';
import '../models/account_model.dart';
import '../services/account_service.dart';

enum SettingsStatus { initial, loading, saving, error, success }

class SettingsController extends ChangeNotifier {
  SettingsController({AccountService? service}) : _service = service ?? AccountService();

  final AccountService _service;
  SettingsStatus status = SettingsStatus.initial;
  UserSettingsModel? settings;
  String? errorMessage;

  bool get isLoading => status == SettingsStatus.loading;
  bool get isSaving => status == SettingsStatus.saving;

  Future<void> load() async {
    status = SettingsStatus.loading;
    errorMessage = null;
    notifyListeners();
    try {
      settings = await _service.fetchSettings();
      AppThemeController.instance.setTheme(settings!.theme);
      AppThemeController.instance.setFontSize(settings!.fontSize);
      await AppLocaleController.instance.setFromBackend(settings!.language);
      status = SettingsStatus.success;
    } on ApiException catch (error) {
      status = SettingsStatus.error;
      errorMessage = error.message;
    } catch (_) {
      status = SettingsStatus.error;
      errorMessage = 'تعذر تحميل الإعدادات.';
    }
    notifyListeners();
  }

  Future<void> update(UserSettingsModel next) async {
    final previous = settings;
    // Optimistic UI, rolled back below if the server rejects the change so the
    // screen never shows a preference that was not persisted.
    settings = next;
    status = SettingsStatus.saving;
    errorMessage = null;
    // Apply the language immediately so the whole app switches language and
    // direction without waiting for (or depending on) the network call. The
    // local preference is authoritative and persists across restarts.
    await AppLocaleController.instance.setLanguage(next.language);
    notifyListeners();
    try {
      settings = await _service.updateSettings(next);
      AppThemeController.instance.setTheme(settings!.theme);
      AppThemeController.instance.setFontSize(settings!.fontSize);
      status = SettingsStatus.success;
    } on ApiException catch (error) {
      settings = previous;
      final prevSettings = previous;
      if (prevSettings != null) {
        await AppLocaleController.instance.setLanguage(prevSettings.language);
      }
      status = SettingsStatus.error;
      errorMessage = error.message;
    } catch (_) {
      settings = previous;
      final prevSettings = previous;
      if (prevSettings != null) {
        await AppLocaleController.instance.setLanguage(prevSettings.language);
      }
      status = SettingsStatus.error;
      errorMessage = 'تعذر حفظ الإعدادات.';
    }
    notifyListeners();
  }

  Future<bool> changePassword({required String current, required String next, required String confirmation}) async {
    try {
      await _service.changePassword(currentPassword: current, newPassword: next, confirmation: confirmation);
      return true;
    } on ApiException catch (error) {
      errorMessage = error.message;
    } catch (_) {
      errorMessage = 'تعذر تغيير كلمة المرور.';
    }
    notifyListeners();
    return false;
  }

  Future<bool> logoutOthers() async {
    try {
      await _service.logoutOthers();
      return true;
    } on ApiException catch (error) {
      errorMessage = error.message;
    }
    notifyListeners();
    return false;
  }

  Future<bool> revokeSession(int id) async {
    try {
      await _service.revokeSession(id);
      return true;
    } on ApiException catch (error) {
      errorMessage = error.message;
    }
    notifyListeners();
    return false;
  }

  Future<bool> logoutAll() async {
    try {
      await _service.logoutAll();
      return true;
    } on ApiException catch (error) {
      errorMessage = error.message;
    }
    notifyListeners();
    return false;
  }

  Future<bool> deleteAccount(String password) async {
    try {
      await _service.deleteAccount(password);
      return true;
    } on ApiException catch (error) {
      errorMessage = error.message;
    }
    notifyListeners();
    return false;
  }
}
