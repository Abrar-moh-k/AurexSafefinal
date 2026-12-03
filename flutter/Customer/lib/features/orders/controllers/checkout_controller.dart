import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../auth/models/auth_user.dart';
import '../../cart/models/cart_model.dart';
import '../models/order_model.dart';
import '../services/order_service.dart';
import '../../addresses/models/customer_address_model.dart';
import '../../addresses/services/address_service.dart';

enum CheckoutStatus { initial, loading, ready, submitting, success, error }

class CheckoutController extends ChangeNotifier {
  CheckoutController({OrderService? service}) : _service = service ?? OrderService();

  final OrderService _service;
  final AddressService _addressService = AddressService();

  CheckoutStatus status = CheckoutStatus.initial;
  CartModel? cart;
  AuthUser? customer;
  OrderModel? createdOrder;
  String paymentMethod = 'cash_on_delivery';
  String? errorMessage;
  List<CustomerAddressModel> savedAddresses = [];
  int? selectedAddressId;

  final governorateController = TextEditingController();
  final cityController = TextEditingController();
  final districtController = TextEditingController();
  final streetController = TextEditingController();
  final detailsController = TextEditingController();
  final notesController = TextEditingController();

  bool get isLoading => status == CheckoutStatus.loading;
  bool get isSubmitting => status == CheckoutStatus.submitting;
  bool get isReady => status == CheckoutStatus.ready;
  bool get isEmpty => cart == null || cart!.items.isEmpty;

  Future<void> load() async {
    if (isLoading || isSubmitting) return;
    status = CheckoutStatus.loading;
    errorMessage = null;
    notifyListeners();
    try {
      final data = await _service.fetchCheckoutData();
      cart = data.cart;
      customer = data.customer;
      _prefillAddress(data.customer.address);
      try {
        savedAddresses = await _addressService.fetchAll();
        final defaultAddress = savedAddresses.where((item) => item.isDefault).isEmpty ? (savedAddresses.isEmpty ? null : savedAddresses.first) : savedAddresses.firstWhere((item) => item.isDefault);
        if (defaultAddress != null) {
          selectedAddressId = defaultAddress.id;
          _prefillSavedAddress(defaultAddress);
        }
      } on ApiException {
        savedAddresses = [];
      }
      status = CheckoutStatus.ready;
    } on ApiException catch (error) {
      status = CheckoutStatus.error;
      errorMessage = error.message;
    } catch (_) {
      status = CheckoutStatus.error;
      errorMessage = 'تعذر تحميل بيانات إتمام الطلب.';
    }
    notifyListeners();
  }

  void selectAddress(CustomerAddressModel address) {
    selectedAddressId = address.id;
    _prefillSavedAddress(address);
    notifyListeners();
  }

  void setPaymentMethod(String value) {
    paymentMethod = value;
    notifyListeners();
  }

  Future<OrderModel?> submitOrder() async {
    if (isSubmitting || isEmpty) return null;
    final address = {
      'governorate': governorateController.text.trim(),
      'city': cityController.text.trim(),
      'district': districtController.text.trim(),
      'street': streetController.text.trim(),
      'details': detailsController.text.trim(),
    };
    if (address.values.any((value) => value.isEmpty)) {
      errorMessage = 'يرجى إكمال عنوان التوصيل قبل تأكيد الطلب.';
      notifyListeners();
      return null;
    }

    status = CheckoutStatus.submitting;
    errorMessage = null;
    notifyListeners();
    try {
      createdOrder = await _service.createOrder(
        deliveryAddress: address,
        paymentMethod: paymentMethod,
        notes: notesController.text,
      );
      status = CheckoutStatus.success;
      notifyListeners();
      return createdOrder;
    } on ApiException catch (error) {
      status = CheckoutStatus.error;
      errorMessage = error.message;
    } catch (_) {
      status = CheckoutStatus.error;
      errorMessage = 'تعذر إنشاء الطلب. حاول مرة أخرى.';
    }
    notifyListeners();
    return null;
  }

  void _prefillSavedAddress(CustomerAddressModel address) {
    _prefillAddress({'governorate': address.governorate, 'city': address.city, 'district': address.district, 'street': address.street, 'details': address.details});
  }

  void _prefillAddress(Map<String, dynamic> address) {
    governorateController.text = address['governorate']?.toString() ?? '';
    cityController.text = address['city']?.toString() ?? '';
    districtController.text = address['district']?.toString() ?? '';
    streetController.text = address['street']?.toString() ?? '';
    detailsController.text = address['details']?.toString() ?? '';
  }

  @override
  void dispose() {
    governorateController.dispose();
    cityController.dispose();
    districtController.dispose();
    streetController.dispose();
    detailsController.dispose();
    notesController.dispose();
    super.dispose();
  }
}
