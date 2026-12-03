import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../models/admin_content_models.dart';

class AdminContentService {
  AdminContentService({ApiClient? apiClient})
      : _apiClient = apiClient ??
            ApiClient(
              tokenStorage: TokenStorage(
                key: 'aurexsafe_admin_access_token',
              ),
            );

  final ApiClient _apiClient;

  Future<Map<String, dynamic>> _get(
    String path,
    Map<String, String> query,
  ) async {
    final queryString = Uri(queryParameters: query).query;
    return _apiClient.get('$path?$queryString');
  }

  Future<AdminCouponPage> coupons({
    String search = '',
    String? status,
    int page = 1,
  }) async {
    final payload = await _get(
      AppConstants.adminCouponsPath,
      {
        'page': '$page',
        'per_page': '20',
        if (search.trim().isNotEmpty) 'search': search.trim(),
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );

    return AdminCouponPage(
      items: _contentList(payload['data'], AdminCouponItem.fromJson),
      meta: AdminContentPagination.fromJson(payload['meta']),
    );
  }

  Future<AdminBannerPage> banners({
    String search = '',
    String? status,
    int page = 1,
  }) async {
    final payload = await _get(
      AppConstants.adminBannersPath,
      {
        'page': '$page',
        'per_page': '20',
        if (search.trim().isNotEmpty) 'search': search.trim(),
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );

    return AdminBannerPage(
      items: _contentList(payload['data'], AdminBannerItem.fromJson),
      meta: AdminContentPagination.fromJson(payload['meta']),
    );
  }

  Future<AdminAuditPage> auditLogs({
    String search = '',
    String? action,
    int page = 1,
  }) async {
    final payload = await _get(
      AppConstants.adminActivityLogsPath,
      {
        'page': '$page',
        'per_page': '30',
        if (search.trim().isNotEmpty) 'search': search.trim(),
        if (action != null && action.isNotEmpty) 'action': action,
      },
    );

    return AdminAuditPage(
      items: _contentList(payload['data'], AdminAuditItem.fromJson),
      meta: AdminContentPagination.fromJson(payload['meta']),
    );
  }

  Future<void> createCoupon(Map<String, dynamic> body) {
    return _apiClient.post(AppConstants.adminCouponsPath, body: body).then((_) {});
  }

  Future<void> updateCoupon(int id, Map<String, dynamic> body) {
    return _apiClient.put('${AppConstants.adminCouponsPath}/$id', body: body).then((_) {});
  }

  Future<void> createBanner(Map<String, dynamic> body) {
    return _apiClient.post(AppConstants.adminBannersPath, body: body).then((_) {});
  }

  Future<void> updateBanner(int id, Map<String, dynamic> body) {
    return _apiClient.put('${AppConstants.adminBannersPath}/$id', body: body).then((_) {});
  }

  List<T> _contentList<T>(
    dynamic value,
    T Function(Map<String, dynamic>) parser,
  ) {
    if (value is! List) {
      return <T>[];
    }

    return value.whereType<Map>().map((item) => parser(Map<String, dynamic>.from(item))).toList();
  }
}

class AdminCouponPage {
  const AdminCouponPage({
    required this.items,
    required this.meta,
  });

  final List<AdminCouponItem> items;
  final AdminContentPagination meta;
}

class AdminBannerPage {
  const AdminBannerPage({
    required this.items,
    required this.meta,
  });

  final List<AdminBannerItem> items;
  final AdminContentPagination meta;
}

class AdminAuditPage {
  const AdminAuditPage({
    required this.items,
    required this.meta,
  });

  final List<AdminAuditItem> items;
  final AdminContentPagination meta;
}
