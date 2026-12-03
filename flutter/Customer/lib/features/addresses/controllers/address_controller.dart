import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/customer_address_model.dart';
import '../services/address_service.dart';

enum AddressStatus { initial, loading, ready, error }
class AddressController extends ChangeNotifier {
  AddressController({AddressService? service}) : _service = service ?? AddressService();
  final AddressService _service; AddressStatus status = AddressStatus.initial; List<CustomerAddressModel> addresses = []; String? errorMessage; bool get isLoading => status == AddressStatus.loading; CustomerAddressModel? get defaultAddress => addresses.where((e) => e.isDefault).isEmpty ? null : addresses.firstWhere((e) => e.isDefault);
  Future<void> load() async { status = AddressStatus.loading; errorMessage = null; notifyListeners(); try { addresses = await _service.fetchAll(); status = AddressStatus.ready; } on ApiException catch (e) { status = AddressStatus.error; errorMessage = e.message; } catch (_) { status = AddressStatus.error; errorMessage = 'تعذر تحميل العناوين.'; } notifyListeners(); }
  Future<void> save(Map<String, dynamic> body, {int? id}) async { try { await _service.save(body, id: id); await load(); } on ApiException catch (e) { errorMessage = e.message; notifyListeners(); } }
  Future<void> remove(int id) async { try { await _service.delete(id); addresses.removeWhere((e) => e.id == id); notifyListeners(); } on ApiException catch (e) { errorMessage = e.message; notifyListeners(); } }
  Future<void> setDefault(int id) async { try { await _service.setDefault(id); addresses = addresses.map((e) => CustomerAddressModel(id: e.id, label: e.label, governorate: e.governorate, city: e.city, district: e.district, street: e.street, details: e.details, isDefault: e.id == id)).toList(); notifyListeners(); } on ApiException catch (e) { errorMessage = e.message; notifyListeners(); } }
}
