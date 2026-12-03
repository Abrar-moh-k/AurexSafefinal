import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/service_model.dart';
import '../services/service_service.dart';
import '../../favorites/services/favorite_service.dart';

enum ServiceDetailsStatus { initial, loading, success, error }

class ServiceDetailsController extends ChangeNotifier {
  ServiceDetailsController({ServiceService? service}) : _service = service ?? ServiceService();

  final ServiceService _service;

  ServiceDetailsStatus status = ServiceDetailsStatus.initial;
  ServiceModel? serviceDetails;
  String? errorMessage;

  Future<void> toggleFavorite() async {
    final current = serviceDetails;
    if (current == null) return;
    try {
      final isFavorite = await FavoriteService().toggle(type: 'service', id: current.id);
      serviceDetails = ServiceModel(id: current.id, name: current.name, description: current.description, price: current.price, priceUnit: current.priceUnit, currency: current.currency, images: current.images, rating: current.rating, reviewsCount: current.reviewsCount, vendor: current.vendor, category: current.category, inclusions: current.inclusions, coverageAreas: current.coverageAreas, availableTimeSlots: current.availableTimeSlots, durationMinutes: current.durationMinutes, warrantyMonths: current.warrantyMonths, availabilityStatus: current.availabilityStatus, relatedServices: current.relatedServices, isFavorite: isFavorite);
      notifyListeners();
    } on ApiException catch (error) {
      errorMessage = error.message;
      notifyListeners();
    }
  }

  Future<void> load(int serviceId) async {
    if (status == ServiceDetailsStatus.loading) return;
    status = ServiceDetailsStatus.loading;
    errorMessage = null;
    notifyListeners();
    try {
      serviceDetails = await _service.fetchService(serviceId);
      status = ServiceDetailsStatus.success;
    } on ApiException catch (error) {
      status = ServiceDetailsStatus.error;
      errorMessage = error.message;
    } catch (_) {
      status = ServiceDetailsStatus.error;
      errorMessage = 'تعذر تحميل تفاصيل الخدمة.';
    }
    notifyListeners();
  }
}
