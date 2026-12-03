import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../models/category_model.dart';
import '../services/categories_service.dart';

enum CategoriesStatus {
  initial,
  loading,
  success,
  error,
}

class CategoriesController extends ChangeNotifier {
  CategoriesController({CategoriesService? service})
      : _service = service ?? CategoriesService();

  final CategoriesService _service;
  Timer? _debounce;

  CategoriesStatus status = CategoriesStatus.initial;
  /// Top-level sections (الأقسام الرئيسية) returned by the backend.
  List<CategoryModel> categories = const [];
  /// Detail payload for the currently open section/category.
  Map<String, dynamic>? sectionDetail;
  String? errorMessage;

  bool get isLoading => status == CategoriesStatus.loading;

  Future<void> load({String query = '', bool refresh = false}) async {
    if (isLoading) return;
    if (!refresh && query.isEmpty && status == CategoriesStatus.success) return;

    status = CategoriesStatus.loading;
    errorMessage = null;
    notifyListeners();

    try {
      categories = await _service.fetchCategories(query: query);
      status = CategoriesStatus.success;
    } on ApiException catch (error) {
      status = CategoriesStatus.error;
      errorMessage = error.message;
    }
    notifyListeners();
  }

  Future<void> loadSection(int id) async {
    status = CategoriesStatus.loading;
    errorMessage = null;
    notifyListeners();

    try {
      sectionDetail = await _service.fetchSection(id);
      status = CategoriesStatus.success;
    } on ApiException catch (error) {
      status = CategoriesStatus.error;
      errorMessage = error.message;
      sectionDetail = null;
    }
    notifyListeners();
  }

  void search(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      load(query: query.trim(), refresh: true);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}
