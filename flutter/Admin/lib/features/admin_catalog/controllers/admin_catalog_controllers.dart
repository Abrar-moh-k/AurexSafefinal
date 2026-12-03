import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/admin_catalog_models.dart';
import '../services/admin_catalog_services.dart';

enum AdminCatalogState { idle, loading, loaded, error }

class AdminCategoriesController extends ChangeNotifier {
  AdminCategoriesController({AdminCategoriesService? service}) : _service = service ?? AdminCategoriesService();
  final AdminCategoriesService _service;
  AdminCatalogState state = AdminCatalogState.idle;
  AdminCategoriesPage? pageData;
  String search = '';
  String? status;
  String? errorMessage;
  Future<void> load({int page = 1}) async { state = AdminCatalogState.loading; errorMessage = null; notifyListeners(); try { pageData = await _service.fetch(search: search, status: status, page: page); state = AdminCatalogState.loaded; } on ApiException catch (error) { errorMessage = error.message; state = AdminCatalogState.error; } catch (_) { errorMessage = 'تعذر تحميل التصنيفات.'; state = AdminCatalogState.error; } notifyListeners(); }
  Future<bool> save({int? id, required Map<String, dynamic> body}) async { try { if (id == null) {
    await _service.create(body);
  } else {
    await _service.update(id, body);
  } await load(page: pageData?.meta.currentPage ?? 1); return true; } on ApiException catch (error) { errorMessage = error.message; notifyListeners(); return false; } }
  Future<bool> delete(int id) async { try { await _service.delete(id); await load(page: pageData?.meta.currentPage ?? 1); return true; } on ApiException catch (error) { errorMessage = error.message; notifyListeners(); return false; } }
}

class AdminProductsController extends ChangeNotifier {
  AdminProductsController({AdminProductsService? service}) : _service = service ?? AdminProductsService();
  final AdminProductsService _service;
  AdminCatalogState state = AdminCatalogState.idle;
  AdminCatalogPage? pageData;
  AdminCatalogItem? selected;
  String search = '';
  String? status;
  String? errorMessage;
  Future<void> load({int page = 1}) async { state = AdminCatalogState.loading; errorMessage = null; notifyListeners(); try { pageData = await _service.fetch(search: search, status: status, page: page); state = AdminCatalogState.loaded; } on ApiException catch (error) { errorMessage = error.message; state = AdminCatalogState.error; } catch (_) { errorMessage = 'تعذر تحميل المنتجات.'; state = AdminCatalogState.error; } notifyListeners(); }
  Future<void> open(int id) async { try { selected = await _service.show(id); notifyListeners(); } on ApiException catch (error) { errorMessage = error.message; notifyListeners(); } }
  Future<void> action(int id, String action, {String? reason}) async { try { await _service.action(id, action, reason: reason); await load(page: pageData?.meta.currentPage ?? 1); } on ApiException catch (error) { errorMessage = error.message; notifyListeners(); } }
}

class AdminServicesController extends ChangeNotifier {
  AdminServicesController({AdminServicesService? service}) : _service = service ?? AdminServicesService();
  final AdminServicesService _service;
  AdminCatalogState state = AdminCatalogState.idle;
  AdminCatalogPage? pageData;
  AdminCatalogItem? selected;
  String search = '';
  String? status;
  String? errorMessage;
  Future<void> load({int page = 1}) async { state = AdminCatalogState.loading; errorMessage = null; notifyListeners(); try { pageData = await _service.fetch(search: search, status: status, page: page); state = AdminCatalogState.loaded; } on ApiException catch (error) { errorMessage = error.message; state = AdminCatalogState.error; } catch (_) { errorMessage = 'تعذر تحميل الخدمات.'; state = AdminCatalogState.error; } notifyListeners(); }
  Future<void> open(int id) async { try { selected = await _service.show(id); notifyListeners(); } on ApiException catch (error) { errorMessage = error.message; notifyListeners(); } }
  Future<void> action(int id, String action, {String? reason}) async { try { await _service.action(id, action, reason: reason); await load(page: pageData?.meta.currentPage ?? 1); } on ApiException catch (error) { errorMessage = error.message; notifyListeners(); } }
}
