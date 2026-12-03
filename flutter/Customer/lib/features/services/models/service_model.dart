class ServiceModel {
  const ServiceModel({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.priceUnit,
    required this.currency,
    required this.images,
    required this.rating,
    required this.reviewsCount,
    required this.vendor,
    required this.category,
    required this.inclusions,
    required this.coverageAreas,
    required this.availableTimeSlots,
    required this.durationMinutes,
    required this.warrantyMonths,
    required this.availabilityStatus,
    required this.relatedServices,
    this.isFavorite = false,
  });

  final int id;
  final String name;
  final String description;
  final double price;
  final String priceUnit;
  final String currency;
  final List<String> images;
  final double rating;
  final int reviewsCount;
  final Map<String, dynamic> vendor;
  final Map<String, dynamic> category;
  final List<String> inclusions;
  final List<String> coverageAreas;
  final List<String> availableTimeSlots;
  final int? durationMinutes;
  final int? warrantyMonths;
  final String availabilityStatus;
  final List<ServiceModel> relatedServices;
  final bool isFavorite;

  String? get primaryImage => images.isEmpty ? null : images.first;
  String get vendorName => vendor['name']?.toString() ?? '—';
  String get categoryName => category['name']?.toString() ?? 'خدمة تقنية';
  bool get isAvailable => availabilityStatus == 'available';

  factory ServiceModel.fromJson(Map<String, dynamic> json, {List<ServiceModel> related = const []}) {
    final rawImages = json['images'];
    final imageUrl = json['image_url']?.toString();
    final images = rawImages is List
        ? rawImages.map((value) => value.toString()).where((value) => value.isNotEmpty).toList()
        : <String>[];
    if (images.isEmpty && imageUrl != null && imageUrl.isNotEmpty) images.add(imageUrl);

    return ServiceModel(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      price: _asDouble(json['price']),
      priceUnit: json['price_unit']?.toString() ?? 'per service',
      currency: json['currency']?.toString() ?? 'SAR',
      images: images,
      rating: _asDouble(json['rating']),
      reviewsCount: _asInt(json['reviews_count']),
      vendor: json['vendor'] is Map ? Map<String, dynamic>.from(json['vendor'] as Map) : const {},
      category: json['category'] is Map ? Map<String, dynamic>.from(json['category'] as Map) : const {},
      inclusions: _asStrings(json['inclusions']),
      coverageAreas: _asStrings(json['coverage_areas']),
      availableTimeSlots: _asStrings(json['available_time_slots']),
      durationMinutes: json['duration_minutes'] == null ? null : _asInt(json['duration_minutes']),
      warrantyMonths: json['warranty_months'] == null ? null : _asInt(json['warranty_months']),
      availabilityStatus: json['availability_status']?.toString() ?? 'available',
      relatedServices: related,
      isFavorite: json['is_favorite'] == true,
    );
  }

  ServiceModel withRelated(List<ServiceModel> services) => ServiceModel(
        id: id,
        name: name,
        description: description,
        price: price,
        priceUnit: priceUnit,
        currency: currency,
        images: images,
        rating: rating,
        reviewsCount: reviewsCount,
        vendor: vendor,
        category: category,
        inclusions: inclusions,
        coverageAreas: coverageAreas,
        availableTimeSlots: availableTimeSlots,
        durationMinutes: durationMinutes,
        warrantyMonths: warrantyMonths,
        availabilityStatus: availabilityStatus,
        relatedServices: services,
        isFavorite: isFavorite,
      );
}

int _asInt(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

double _asDouble(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

List<String> _asStrings(dynamic value) {
  if (value is! List) return const [];
  return value.map((item) => item.toString()).where((item) => item.isNotEmpty).toList();
}
