import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../models/marketplace_item.dart';
import '../services/search_service.dart';

enum SearchStatus {
  initial,
  loading,
  success,
  empty,
  error,
}

class SearchController extends ChangeNotifier {
  SearchController({SearchService? service}) : _service = service ?? SearchService();

  final SearchService _service;
  Timer? _debounce;

  SearchStatus status = SearchStatus.initial;
  List<MarketplaceItem> items = const [];
  String? errorMessage;
  String query = '';
  String type = 'all';
  int? categoryId;
  String sort = 'newest';
  int total = 0;
  int lastPage = 1;
  int page = 1;

  // Section-7 filters.
  SearchFilters filters = const SearchFilters();

  bool get isLoading => status == SearchStatus.loading;
  bool get hasMore => page < lastPage;

  Future<void> runSearch({
    required String value,
    String? selectedType,
    int? selectedCategoryId,
    String? selectedSort,
    SearchFilters? selectedFilters,
    bool reset = true,
  }) async {
    query = value.trim();
    if (selectedType != null) type = selectedType;
    if (selectedCategoryId != null || selectedType == null) categoryId = selectedCategoryId;
    if (selectedSort != null) sort = selectedSort;
    if (selectedFilters != null) filters = selectedFilters;
    if (query.isEmpty && categoryId == null && filters.isEmpty) {
      items = const [];
      total = 0;
      status = SearchStatus.initial;
      notifyListeners();
      return;
    }

    final requestedPage = reset ? 1 : page + 1;
    if (isLoading) return;
    status = SearchStatus.loading;
    errorMessage = null;
    notifyListeners();

    try {
      final result = await _service.search(
        query: query,
        type: type,
        categoryId: categoryId,
        sort: sort,
        page: requestedPage,
        filters: filters,
      );
      page = requestedPage;
      lastPage = result.lastPage;
      total = result.total;
      items = reset ? result.items : [...items, ...result.items];
      status = items.isEmpty ? SearchStatus.empty : SearchStatus.success;
    } on ApiException catch (error) {
      status = SearchStatus.error;
      errorMessage = error.message;
    }
    notifyListeners();
  }

  void scheduleSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () {
      runSearch(value: value);
    });
  }

  Future<void> loadMore() async {
    if (!hasMore || isLoading || (query.isEmpty && categoryId == null && filters.isEmpty)) return;
    await runSearch(value: query, reset: false);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}
