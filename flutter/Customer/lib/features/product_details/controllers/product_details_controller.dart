import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/product_details.dart';
import '../models/product_variant.dart';
import '../services/product_details_service.dart';
import '../../favorites/services/favorite_service.dart';

enum ProductDetailsStatus {
  initial,
  loading,
  success,
  error,
}

class ProductDetailsController extends ChangeNotifier {
  ProductDetailsController({ProductDetailsService? service})
      : _service = service ?? ProductDetailsService();

  final ProductDetailsService _service;

  ProductDetailsStatus status = ProductDetailsStatus.initial;
  ProductDetails? product;
  String? errorMessage;
  String? actionMessage;
  bool actionLoading = false;
  int quantity = 1;
  ProductVariant? selectedVariant;

  bool get isLoading => status == ProductDetailsStatus.loading;
  int get availableStock => selectedVariant?.stockQuantity ?? product?.stockQuantity ?? 0;
  bool get canIncrease => product != null && quantity < availableStock;

  Future<void> load(int productId) async {
    if (isLoading) return;
    status = ProductDetailsStatus.loading;
    errorMessage = null;
    notifyListeners();

    try {
      product = await _service.fetchProduct(productId);
      quantity = 1;
      selectedVariant = null;
      status = ProductDetailsStatus.success;
    } on ApiException catch (error) {
      status = ProductDetailsStatus.error;
      errorMessage = error.message;
    }
    notifyListeners();
  }

  void selectVariant(ProductVariant? variant) {
    selectedVariant = variant;
    quantity = 1;
    notifyListeners();
  }

  void increment() {
    if (canIncrease) {
      quantity++;
      notifyListeners();
    }
  }

  void decrement() {
    if (quantity > 1) {
      quantity--;
      notifyListeners();
    }
  }

  Future<void> toggleFavorite() async {
    final current = product;
    if (current == null) return;
    try {
      final isFavorite = await FavoriteService().toggle(type: 'product', id: current.id);
      product = ProductDetails(id: current.id, name: current.name, description: current.description, price: current.price, currency: current.currency, compareAtPrice: current.compareAtPrice, model3dUrl: current.model3dUrl, variants: current.variants, images: current.images, specifications: current.specifications, stockQuantity: current.stockQuantity, rating: current.rating, reviewsCount: current.reviewsCount, sku: current.sku, vendorName: current.vendorName, categoryName: current.categoryName, relatedProducts: current.relatedProducts, isFavorite: isFavorite);
      actionMessage = isFavorite ? 'تمت الإضافة إلى المفضلة' : 'تمت الإزالة من المفضلة';
      notifyListeners();
    } on ApiException catch (error) {
      actionMessage = error.message;
      notifyListeners();
    }
  }

  Future<bool> addToCart() async {
    final current = product;
    if (current == null || actionLoading) return false;
    actionLoading = true;
    actionMessage = null;
    notifyListeners();
    try {
      final payload = await _service.addToCart(productId: current.id, quantity: quantity, variantId: selectedVariant?.id);
      actionMessage = payload['message']?.toString() ?? 'Product added to cart.';
      return true;
    } on ApiException catch (error) {
      actionMessage = error.message;
      return false;
    } finally {
      actionLoading = false;
      notifyListeners();
    }
  }
}
