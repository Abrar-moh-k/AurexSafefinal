import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/home_data.dart';
import '../services/home_service.dart';

enum HomeStatus {
  initial,
  loading,
  success,
  error,
}

class HomeController extends ChangeNotifier {
  HomeController({HomeService? service}) : _service = service ?? HomeService();

  final HomeService _service;

  HomeStatus status = HomeStatus.initial;
  HomeData? data;
  String? errorMessage;

  bool get isLoading => status == HomeStatus.loading;
  bool get isEmpty => data != null &&
      data!.categories.isEmpty &&
      data!.featuredProducts.isEmpty &&
      data!.featuredServices.isEmpty;

  Future<void> load({bool refresh = false}) async {
    if (isLoading) return;
    if (!refresh && status == HomeStatus.success) return;

    status = HomeStatus.loading;
    errorMessage = null;
    notifyListeners();

    try {
      data = await _service.fetchHome();
      status = HomeStatus.success;
    } on ApiException catch (error) {
      status = HomeStatus.error;
      errorMessage = error.message;
    }

    notifyListeners();
  }
}
