import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/favorite_model.dart';
import '../services/favorite_service.dart';

enum FavoriteStatus { initial, loading, ready, error }

class FavoriteController extends ChangeNotifier {
  FavoriteController({FavoriteService? service}) : _service = service ?? FavoriteService();
  final FavoriteService _service;
  FavoriteStatus status = FavoriteStatus.initial;
  List<FavoriteModel> favorites = [];
  String selectedType = 'product';
  String? errorMessage;

  List<FavoriteModel> get visibleFavorites => favorites.where((item) => item.itemType == selectedType).toList();
  bool get isLoading => status == FavoriteStatus.loading;

  Future<void> load({String? type}) async {
    selectedType = type ?? selectedType;
    status = FavoriteStatus.loading;
    errorMessage = null;
    notifyListeners();
    try {
      favorites = await _service.fetchAll();
      status = FavoriteStatus.ready;
    } on ApiException catch (error) {
      status = FavoriteStatus.error;
      errorMessage = error.message;
    } catch (_) {
      status = FavoriteStatus.error;
      errorMessage = 'تعذر تحميل المفضلة.';
    }
    notifyListeners();
  }

  Future<bool> toggle({required String type, required int id}) async {
    try {
      final isFavorite = await _service.toggle(type: type, id: id);
      if (!isFavorite) favorites.removeWhere((item) => item.itemType == type && item.itemId == id);
      await load(type: selectedType);
      return isFavorite;
    } on ApiException catch (error) {
      errorMessage = error.message;
      notifyListeners();
      return false;
    }
  }

  /// Removes a favourite on the server and mirrors it locally.
  ///
  /// Returns `true` only when the server confirmed the deletion; the UI must
  /// not show a success message otherwise.
  Future<bool> remove(FavoriteModel item) async {
    errorMessage = null;
    try {
      await _service.remove(type: item.itemType, id: item.itemId);
      favorites.removeWhere(
        (favorite) => favorite.id == item.id || (favorite.itemType == item.itemType && favorite.itemId == item.itemId),
      );
      notifyListeners();
      return true;
    } on ApiException catch (error) {
      errorMessage = error.message;
      notifyListeners();
      return false;
    } catch (_) {
      errorMessage = 'تعذر حذف العنصر من المفضلة.';
      notifyListeners();
      return false;
    }
  }

  void selectType(String type) {
    selectedType = type;
    notifyListeners();
  }
}
