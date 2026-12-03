import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/review_model.dart';
import '../services/review_service.dart';

enum ReviewStatus { initial, loading, ready, error }
class ReviewController extends ChangeNotifier {
  ReviewController({ReviewService? service}) : _service = service ?? ReviewService();
  final ReviewService _service; ReviewStatus status = ReviewStatus.initial; List<ReviewModel> reviews = []; String? errorMessage; int selectedRating = 5; bool get isLoading => status == ReviewStatus.loading;
  Future<void> loadFor({required String type, required int id}) async { status = ReviewStatus.loading; errorMessage = null; notifyListeners(); try { reviews = await _service.fetchFor(type: type, id: id); status = ReviewStatus.ready; } on ApiException catch (e) { status = ReviewStatus.error; errorMessage = e.message; } catch (_) { status = ReviewStatus.error; errorMessage = 'تعذر تحميل التقييمات.'; } notifyListeners(); }
  Future<bool> create({required String type, required int itemId, required String body, String? title, int? orderId, int? serviceRequestId}) async { try { await _service.create(type: type, itemId: itemId, rating: selectedRating, title: title, body: body, orderId: orderId, serviceRequestId: serviceRequestId); return true; } on ApiException catch (e) { errorMessage = e.message; notifyListeners(); return false; } }
  void setRating(int value) { selectedRating = value; notifyListeners(); }
}
