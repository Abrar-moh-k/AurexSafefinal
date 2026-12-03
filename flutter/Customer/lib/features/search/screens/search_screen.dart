import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../../../models/marketplace_item.dart';
import '../../home/widgets/customer_bottom_navigation.dart';
import '../controllers/search_controller.dart' as search_feature;
import '../services/search_service.dart';
import '../widgets/search_filter_sheet.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/app_async_state.dart';
import '../../../core/widgets/responsive_masonry.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({
    super.key,
    this.initialQuery = '',
    this.initialType = 'all',
    this.initialCategoryId,
    this.initialCategoryName,
  });

  final String initialQuery;
  final String initialType;
  final int? initialCategoryId;
  final String? initialCategoryName;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final search_feature.SearchController _controller;
  late final TextEditingController _queryController;
  final List<String> _recentSearches = [
    'Safety Helmet',
    'Fire Alarm',
    'CCTV Camera',
    'Smoke Detector',
  ];

  @override
  void initState() {
    super.initState();
    _controller = search_feature.SearchController();
    _queryController = TextEditingController(text: widget.initialQuery);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_queryController.text.trim().isNotEmpty || widget.initialCategoryId != null) {
        _controller.runSearch(
          value: _queryController.text,
          selectedType: widget.initialType,
          selectedCategoryId: widget.initialCategoryId,
        );
      }
    });
  }

  @override
  void dispose() {
    _queryController.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _submitSearch([String? value]) {
    final query = (value ?? _queryController.text).trim();
    if (query.isEmpty && _controller.categoryId == null) return;
    _queryController.text = query;
    _controller.runSearch(
      value: query,
      selectedType: _controller.type,
      selectedCategoryId: _controller.categoryId,
    );
    _recentSearches.remove(query);
    _recentSearches.insert(0, query);
    if (_recentSearches.length > 6) _recentSearches.removeLast();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: const Color(0xFFF8F9FA),
          appBar: AppBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19, color: Color(0xFF111111)),
            ),
            title: Text(
              AppLocalizations.translateEnglish('Search'),
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF111111),
              ),
            ),
            actions: [
              IconButton(
                onPressed: () => _showFilterInfo(context),
                icon: const Icon(Icons.tune_rounded, color: Color(0xFFE85D04)),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: Column(
            children: [
              _SearchField(
                controller: _queryController,
                onSubmitted: _submitSearch,
                onClear: () {
                  _queryController.clear();
                  _controller.runSearch(value: '', selectedFilters: const SearchFilters());
                },
              ),
              if (_controller.query.isEmpty) _RecentSearches(onTap: _submitSearch),
              _FilterBar(
                selectedType: _controller.type,
                selectedSort: _controller.sort,
                onTypeChanged: (type) => _controller.runSearch(
                  value: _queryController.text,
                  selectedType: type,
                ),
                onSortChanged: (sort) => _controller.runSearch(
                  value: _queryController.text,
                  selectedSort: sort,
                ),
              ),
              Expanded(child: _buildResults(context)),
            ],
          ),
          bottomNavigationBar: const CustomerBottomNavigation(currentIndex: 0),
        );
      },
    );
  }

  Widget _buildResults(BuildContext context) {
    if (_controller.status == search_feature.SearchStatus.initial) {
      return const _SearchHint();
    }
    if (_controller.status == search_feature.SearchStatus.loading && _controller.items.isEmpty) {
      return AppLoadingState(message: AppLocalizations.translate('جارٍ البحث...'));
    }
    if (_controller.status == search_feature.SearchStatus.error && _controller.items.isEmpty) {
      return AppErrorState(
        message: _controller.errorMessage ?? AppLocalizations.translateEnglish('Network error. Please try again.'),
        onRetry: _submitSearch,
      );
    }
    if (_controller.status == search_feature.SearchStatus.empty) {
      return AppEmptyState(
        icon: Icons.search_off_rounded,
        message: AppLocalizations.translateEnglish('No results found\nTry another keyword'),
      );
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.pixels >= notification.metrics.maxScrollExtent - 120) {
          _controller.loadMore();
        }
        return false;
      },
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          ResponsiveMasonry(
            itemCount: _controller.items.length,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemBuilder: (context, index) {
              final item = _controller.items[index];
              return _SearchResultCard(
                item: item,
                onTap: () => Navigator.of(context).pushNamed(
                  item.isVendor
                      ? AppRoutes.vendorStore
                      : item.isService
                          ? AppRoutes.serviceDetails
                          : AppRoutes.productDetails,
                  arguments: item,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  void _showFilterInfo(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => SearchFilterSheet(
        filters: _controller.filters,
        onApply: (filters) => _controller.runSearch(
          value: _queryController.text,
          selectedFilters: filters,
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onSubmitted, required this.onClear});

  final TextEditingController controller;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: TextField(
        controller: controller,
        onSubmitted: onSubmitted,
        textInputAction: TextInputAction.search,
        style: const TextStyle(fontFamily: 'Poppins', fontSize: 14, color: Color(0xFF111111)),
        decoration: InputDecoration(
          hintText: AppLocalizations.translateEnglish("Search products, services or vendors..."),
          hintStyle: const TextStyle(color: Color(0xFF777777), fontFamily: 'Poppins', fontSize: 13),
          prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFFE85D04)),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(onPressed: onClear, icon: const Icon(Icons.close_rounded, color: Color(0xFF777777))),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: const BorderSide(color: Color(0xFFE85D04), width: 1.5)),
        ),
      ),
    );
  }
}

class _RecentSearches extends StatelessWidget {
  const _RecentSearches({required this.onTap});

  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final values = <String>['Safety Helmet', 'Fire Alarm', 'CCTV Camera', 'Smoke Detector'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: values
            .map(
              (value) => ActionChip(
                avatar: const Icon(Icons.history_rounded, size: 16, color: Color(0xFFE85D04)),
                label: Text(AppLocalizations.translateEnglish(value),
                    style: const TextStyle(fontFamily: 'Poppins', fontSize: 12, fontWeight: FontWeight.w600)),
                backgroundColor: Colors.white,
                side: const BorderSide(color: Color(0xFFE5E7EB)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                onPressed: () => onTap(value),
              ),
            )
            .toList(),
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.selectedType,
    required this.selectedSort,
    required this.onTypeChanged,
    required this.onSortChanged,
  });

  final String selectedType;
  final String selectedSort;
  final ValueChanged<String> onTypeChanged;
  final ValueChanged<String> onSortChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 50,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        children: [
          for (final option in [
            ('all', AppLocalizations.translateEnglish('All')),
            ('product', AppLocalizations.translateEnglish('Products')),
            ('service', AppLocalizations.translateEnglish('Services')),
          ])
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(option.$2, style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600)),
                selected: selectedType == option.$1,
                selectedColor: const Color(0xFFE85D04),
                backgroundColor: Colors.white,
                labelStyle: TextStyle(
                  color: selectedType == option.$1 ? Colors.white : const Color(0xFF111111),
                  fontFamily: 'Poppins',
                ),
                side: BorderSide(color: selectedType == option.$1 ? const Color(0xFFE85D04) : const Color(0xFFE5E7EB)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                onSelected: (_) => onTypeChanged(option.$1),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: selectedSort,
                  dropdownColor: Colors.white,
                  style: const TextStyle(fontFamily: 'Poppins', color: Color(0xFF111111), fontSize: 13),
                  items: [
                    DropdownMenuItem(
                        value: 'newest',
                        child: Text(AppLocalizations.translateEnglish("Newest"),
                            style: const TextStyle(fontFamily: 'Poppins'))),
                    DropdownMenuItem(
                        value: 'price_asc',
                        child: Text(AppLocalizations.translateEnglish("Price: Low to High"),
                            style: const TextStyle(fontFamily: 'Poppins'))),
                    DropdownMenuItem(
                        value: 'rating',
                        child: Text(AppLocalizations.translateEnglish("Highest Rating"),
                            style: const TextStyle(fontFamily: 'Poppins'))),
                    DropdownMenuItem(
                        value: 'bestseller',
                        child: Text(AppLocalizations.translateEnglish("Bestsellers"),
                            style: const TextStyle(fontFamily: 'Poppins'))),
                  ],
                  onChanged: (value) {
                    if (value != null) onSortChanged(value);
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchHint extends StatelessWidget {
  const _SearchHint();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.manage_search_rounded, size: 62, color: Color(0xFFE85D04)),
          const SizedBox(height: 12),
          Text(
            AppLocalizations.translateEnglish('Search products, services or vendors...'),
            style: const TextStyle(fontFamily: 'Poppins', color: Color(0xFF777777), fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _SearchResultCard extends StatelessWidget {
  const _SearchResultCard({required this.item, required this.onTap});

  final MarketplaceItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 85,
                    height: 85,
                    child: item.imageUrl == null
                        ? Container(
                            color: const Color(0xFFF8F9FA),
                            child: const Icon(Icons.security_outlined, color: Color(0xFFE85D04), size: 34),
                          )
                        : Image.network(
                            item.imageUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              color: const Color(0xFFF8F9FA),
                              child: const Icon(Icons.security_outlined, color: Color(0xFFE85D04), size: 34),
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF111111),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.vendorName ?? AppLocalizations.translateEnglish('AurexSafe Vendor'),
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11,
                          color: Color(0xFF777777),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            item.price == null
                                ? AppLocalizations.translateEnglish('Contact vendor')
                                : '${item.price!.toStringAsFixed(0)} ${item.currency}',
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFE85D04),
                            ),
                          ),
                          const Spacer(),
                          if (item.rating != null) ...[
                            const Icon(Icons.star_rounded, size: 16, color: Color(0xFFE99A32)),
                            const SizedBox(width: 3),
                            Text(
                              item.rating!.toStringAsFixed(1),
                              style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF111111)),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton(
                          onPressed: onTap,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(90, 32),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            side: const BorderSide(color: Color(0xFFE85D04)),
                            foregroundColor: const Color(0xFFE85D04),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: Text(
                            AppLocalizations.translateEnglish("View Details"),
                            style: const TextStyle(fontFamily: 'Poppins', fontSize: 11, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
