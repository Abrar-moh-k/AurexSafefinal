import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/cart_model.dart';
import '../services/cart_service.dart';

enum CartStatus {
  initial,
  loading,
  success,
  empty,
  error,
}

class CartController extends ChangeNotifier {
  CartController({CartService? service}) : _service = service ?? CartService();

  final CartService _service;

  CartStatus status = CartStatus.initial;
  CartModel? cart;
  String? errorMessage;
  bool actionLoading = false;

  bool get isLoading => status == CartStatus.loading;
  bool get isEmpty => cart == null || cart!.items.isEmpty;

  Future<void> load() async {
    if (isLoading) return;
    status = CartStatus.loading;
    errorMessage = null;
    notifyListeners();
    try {
      cart = await _service.fetchCart();
      status = cart!.items.isEmpty ? CartStatus.empty : CartStatus.success;
    } on ApiException catch (error) {
      status = CartStatus.error;
      errorMessage = error.message;
    }
    notifyListeners();
  }

  Future<void> updateQuantity(int itemId, int quantity) async {
    if (quantity < 1 || actionLoading) return;
    await _runAction(() => _service.update(itemId: itemId, quantity: quantity));
  }

  Future<void> removeItem(int itemId) async {
    if (actionLoading) return;
    await _runAction(() => _service.remove(itemId));
  }

  Future<void> applyCoupon(String code) async {
    if (code.trim().isEmpty || actionLoading) return;
    await _runAction(() => _service.applyCoupon(code.trim()));
  }

  Future<void> _runAction(Future<CartModel> Function() action) async {
    actionLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      cart = await action();
      status = cart!.items.isEmpty ? CartStatus.empty : CartStatus.success;
    } on ApiException catch (error) {
      errorMessage = error.message;
    } finally {
      actionLoading = false;
      notifyListeners();
    }
  }
}
