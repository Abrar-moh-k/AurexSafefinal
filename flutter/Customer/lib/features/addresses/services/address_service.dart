import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../models/customer_address_model.dart';

class AddressService {
  AddressService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();
  final ApiClient _apiClient;
  Future<List<CustomerAddressModel>> fetchAll() async { final payload = await _apiClient.get(AppConstants.customerAddressesPath); final data = payload['data']; if (data is! List) throw const ApiException(message: 'Invalid addresses response.'); return data.whereType<Map>().map((e) => CustomerAddressModel.fromJson(Map<String, dynamic>.from(e))).toList(); }
  Future<CustomerAddressModel> save(Map<String, dynamic> body, {int? id}) async { final payload = id == null ? await _apiClient.post(AppConstants.customerAddressesPath, body: body) : await _apiClient.put('${AppConstants.customerAddressesPath}/$id', body: body); final data = payload['data']; if (data is! Map) throw const ApiException(message: 'Invalid address response.'); return CustomerAddressModel.fromJson(Map<String, dynamic>.from(data)); }
  Future<void> delete(int id) async { await _apiClient.delete('${AppConstants.customerAddressesPath}/$id'); }
  Future<CustomerAddressModel> setDefault(int id) async { final payload = await _apiClient.put('${AppConstants.customerAddressesPath}/$id/default'); final data = payload['data']; if (data is! Map) throw const ApiException(message: 'Invalid default address response.'); return CustomerAddressModel.fromJson(Map<String, dynamic>.from(data)); }
}
