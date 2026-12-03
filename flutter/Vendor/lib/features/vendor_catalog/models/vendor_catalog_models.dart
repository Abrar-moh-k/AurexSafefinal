class VendorCategoryOption {
  const VendorCategoryOption({required this.id, required this.name, required this.type});

  final int id;
  final String name;
  final String type;

  factory VendorCategoryOption.fromJson(Map<String, dynamic> json) => VendorCategoryOption(
        id: _i(json['id']),
        name: _s(json['name']),
        type: _s(json['type'], 'both'),
      );
}

class VendorProductItem {
  const VendorProductItem({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.name,
    required this.sku,
    required this.barcode,
    required this.brand,
    required this.modelNumber,
    required this.description,
    required this.price,
    required this.currency,
    required this.stockQuantity,
    required this.reservedQuantity,
    required this.availableQuantity,
    required this.lowStockThreshold,
    required this.minOrderQuantity,
    required this.warrantyMonths,
    required this.isLowStock,
    required this.safetyCertifications,
    required this.imageUrl,
    required this.datasheetUrl,
    required this.model3dUrl,
    required this.status,
    required this.statusReason,
  });

  final int id;
  final int? categoryId;
  final String categoryName;
  final String name;
  final String sku;
  final String barcode;
  final String brand;
  final String modelNumber;
  final String description;
  final double price;
  final String currency;
  final int stockQuantity;
  final int reservedQuantity;
  final int availableQuantity;
  final int lowStockThreshold;
  final int minOrderQuantity;
  final int warrantyMonths;
  final bool isLowStock;
  final List<String> safetyCertifications;
  final String imageUrl;
  final String datasheetUrl;
  final String model3dUrl;
  final String status;
  final String statusReason;

  bool get isHidden => status == 'hidden';

  factory VendorProductItem.fromJson(Map<String, dynamic> json) {
    final cat = json['category'] is Map ? Map<String, dynamic>.from(json['category'] as Map) : <String, dynamic>{};
    final certs = json['safety_certifications'] is List
        ? (json['safety_certifications'] as List).map((e) => e.toString()).toList()
        : <String>[];
    final stock = _i(json['stock_quantity']);
    final reserved = _i(json['reserved_quantity']);
    final threshold = _i(json['low_stock_threshold'], 5);
    final avail = json['available_quantity'] != null ? _i(json['available_quantity']) : (stock - reserved).clamp(0, 999999);
    return VendorProductItem(
      id: _i(json['id']),
      categoryId: json['category_id'] != null ? _i(json['category_id']) : (cat['id'] != null ? _i(cat['id']) : null),
      categoryName: _s(cat['name'], _s(json['category_name'], 'عام')),
      name: _s(json['name']),
      sku: _s(json['sku']),
      barcode: _s(json['barcode']),
      brand: _s(json['brand']),
      modelNumber: _s(json['model_number']),
      description: _s(json['description']),
      price: _d(json['price']),
      currency: _s(json['currency'], 'SAR'),
      stockQuantity: stock,
      reservedQuantity: reserved,
      availableQuantity: avail,
      lowStockThreshold: threshold,
      minOrderQuantity: _i(json['min_order_quantity'], 1),
      warrantyMonths: _i(json['warranty_months']),
      isLowStock: json['is_low_stock'] == true || (avail > 0 && avail <= threshold),
      safetyCertifications: certs,
      imageUrl: _s(json['image_url']),
      datasheetUrl: _s(json['datasheet_url']),
      model3dUrl: _s(json['model_3d_url']),
      status: _s(json['status'], 'pending'),
      statusReason: _s(json['status_reason']),
    );
  }
}

class VendorServiceItem {
  const VendorServiceItem({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.name,
    required this.description,
    required this.price,
    required this.pricingType,
    required this.currency,
    required this.estimatedDurationHours,
    required this.requiresOnsiteInspection,
    required this.coveredCities,
    required this.availabilityStatus,
    required this.imageUrl,
    required this.status,
    required this.statusReason,
  });

  final int id;
  final int? categoryId;
  final String categoryName;
  final String name;
  final String description;
  final double price;
  final String pricingType;
  final String currency;
  final int estimatedDurationHours;
  final bool requiresOnsiteInspection;
  final List<String> coveredCities;
  final String availabilityStatus;
  final String imageUrl;
  final String status;
  final String statusReason;

  factory VendorServiceItem.fromJson(Map<String, dynamic> json) {
    final cat = json['category'] is Map ? Map<String, dynamic>.from(json['category'] as Map) : <String, dynamic>{};
    final cities = json['covered_cities'] is List
        ? (json['covered_cities'] as List).map((e) => e.toString()).toList()
        : <String>[];
    return VendorServiceItem(
      id: _i(json['id']),
      categoryId: json['category_id'] != null ? _i(json['category_id']) : (cat['id'] != null ? _i(cat['id']) : null),
      categoryName: _s(cat['name'], _s(json['category_name'], 'خدمات السلامة')),
      name: _s(json['name']),
      description: _s(json['description']),
      price: _d(json['price']),
      pricingType: _s(json['pricing_type'], 'fixed'),
      currency: _s(json['currency'], 'SAR'),
      estimatedDurationHours: _i(json['estimated_duration_hours'], 2),
      requiresOnsiteInspection: json['requires_onsite_inspection'] == true,
      coveredCities: cities,
      availabilityStatus: _s(json['availability_status'], 'available'),
      imageUrl: _s(json['image_url']),
      status: _s(json['status'], 'pending'),
      statusReason: _s(json['status_reason']),
    );
  }
}

class VendorInventoryLocation {
  const VendorInventoryLocation({
    required this.id,
    required this.name,
    required this.code,
    required this.city,
    required this.address,
    required this.isPrimary,
  });

  final int id;
  final String name;
  final String code;
  final String city;
  final String address;
  final bool isPrimary;

  factory VendorInventoryLocation.fromJson(Map<String, dynamic> json) => VendorInventoryLocation(
        id: _i(json['id']),
        name: _s(json['name']),
        code: _s(json['code']),
        city: _s(json['city']),
        address: _s(json['address']),
        isPrimary: (json['is_default'] ?? json['is_primary']) == true,
      );
}

class VendorInventoryMovement {
  const VendorInventoryMovement({
    required this.id,
    required this.productName,
    required this.sku,
    required this.locationName,
    required this.movementType,
    required this.quantityDelta,
    required this.quantityBefore,
    required this.quantityAfter,
    required this.reason,
    required this.createdAt,
  });

  final int id;
  final String productName;
  final String sku;
  final String locationName;
  final String movementType;
  final int quantityDelta;
  final int quantityBefore;
  final int quantityAfter;
  final String reason;
  final String createdAt;

  factory VendorInventoryMovement.fromJson(Map<String, dynamic> json) => VendorInventoryMovement(
        id: _i(json['id']),
        productName: _s(json['product_name']),
        sku: _s(json['sku']),
        locationName: _s(json['location_name'], 'المستودع الرئيسي'),
        movementType: _s(json['movement_type']),
        quantityDelta: _i(json['quantity_change'] ?? json['quantity_delta']),
        quantityBefore: _i(json['quantity_before']),
        quantityAfter: _i(json['quantity_after']),
        reason: _s(json['reason']),
        createdAt: _s(json['created_at']),
      );
}

class VendorDashboardSummary {
  const VendorDashboardSummary({
    required this.storeName,
    required this.onboardingStatus,
    required this.completionPercentage,
    required this.kpis,
    required this.wallet,
    required this.alerts,
    required this.recentOrders,
    required this.recentServiceRequests,
  });

  final String storeName;
  final String onboardingStatus;
  final int completionPercentage;
  final Map<String, dynamic> kpis;
  final Map<String, dynamic> wallet;
  final List<Map<String, dynamic>> alerts;
  final List<Map<String, dynamic>> recentOrders;
  final List<Map<String, dynamic>> recentServiceRequests;

  factory VendorDashboardSummary.fromJson(Map<String, dynamic> json) {
    final vendor = json['vendor'] is Map ? Map<String, dynamic>.from(json['vendor'] as Map) : <String, dynamic>{};
    return VendorDashboardSummary(
      storeName: _s(vendor['store_name'], 'متجر AurexSafe'),
      onboardingStatus: _s(vendor['onboarding_status'], 'active'),
      completionPercentage: _i(vendor['completion_percentage'], 100),
      kpis: json['kpis'] is Map ? Map<String, dynamic>.from(json['kpis'] as Map) : <String, dynamic>{},
      wallet: json['wallet'] is Map ? Map<String, dynamic>.from(json['wallet'] as Map) : <String, dynamic>{},
      alerts: json['alerts'] is List
          ? (json['alerts'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[],
      recentOrders: json['recent_orders'] is List
          ? (json['recent_orders'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[],
      recentServiceRequests: json['recent_service_requests'] is List
          ? (json['recent_service_requests'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[],
    );
  }
}

String _s(dynamic v, [String fallback = '']) => v?.toString().isNotEmpty == true ? v.toString() : fallback;
int _i(dynamic v, [int fallback = 0]) => v is num ? v.toInt() : int.tryParse(v?.toString() ?? '') ?? fallback;
double _d(dynamic v, [double fallback = 0]) =>
    v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '') ?? fallback;
