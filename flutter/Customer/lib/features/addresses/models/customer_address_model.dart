class CustomerAddressModel {
  const CustomerAddressModel({required this.id, required this.label, required this.governorate, required this.city, required this.district, required this.street, required this.details, required this.isDefault});
  final int id; final String label; final String governorate; final String city; final String? district; final String street; final String? details; final bool isDefault;
  String get summary => [governorate, city, if (district != null && district!.isNotEmpty) district, street].join('، ');
  Map<String, String> toOrderAddress() => {'label': label, 'governorate': governorate, 'city': city, if (district != null) 'district': district!, 'street': street, if (details != null) 'details': details!};
  factory CustomerAddressModel.fromJson(Map<String, dynamic> json) => CustomerAddressModel(id: _int(json['id']), label: json['label']?.toString() ?? 'العنوان', governorate: json['governorate']?.toString() ?? '', city: json['city']?.toString() ?? '', district: json['district']?.toString(), street: json['street']?.toString() ?? '', details: json['details']?.toString(), isDefault: json['is_default'] == true);
}
int _int(dynamic value) => value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? 0;
