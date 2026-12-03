import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/app_async_state.dart';
import '../../../models/marketplace_item.dart';
import '../../home/widgets/catalog_card.dart';

class VendorStoreScreen extends StatefulWidget {
  const VendorStoreScreen({
    super.key,
    required this.vendorId,
    this.initialVendorName,
  });

  final int vendorId;
  final String? initialVendorName;

  @override
  State<VendorStoreScreen> createState() => _VendorStoreScreenState();
}

class _VendorStoreScreenState extends State<VendorStoreScreen> {
  static const _vibrantOrange = Color(0xFFFF6600);
  static const _softPeach = Color(0xFFFFF5EE);
  static const _darkInk = Color(0xFF181A20);

  final ApiClient _api = ApiClient();
  final TextEditingController _searchController = TextEditingController();

  bool _loading = true;
  String? _error;
  String _selectedTab = 'all';
  String _searchQuery = '';

  String _storeName = '';
  String _description = '';
  String _businessType = '';
  String? _logoUrl;
  double _rating = 0;
  int _reviewsCount = 0;
  List<MarketplaceItem> _products = const [];
  List<MarketplaceItem> _services = const [];

  @override
  void initState() {
    super.initState();
    _storeName = widget.initialVendorName?.trim() ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadStore();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadStore() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      if (widget.vendorId > 0) {
        final payload = await _api.get('${AppConstants.customerVendorsPath}/${widget.vendorId}');
        final data = payload['data'] is Map ? Map<String, dynamic>.from(payload['data'] as Map) : <String, dynamic>{};
        final vendor = data['vendor'] is Map ? Map<String, dynamic>.from(data['vendor'] as Map) : <String, dynamic>{};

        final rawProducts = data['products'] is List ? data['products'] as List : const [];
        final rawServices = data['services'] is List ? data['services'] as List : const [];

        if (!mounted) return;
        setState(() {
          _storeName = vendor['name']?.toString() ?? _storeName;
          _description = vendor['description']?.toString() ?? '';
          _businessType = vendor['business_type']?.toString() ?? '';
          _logoUrl = MarketplaceItem.normalizeImageUrl(vendor['logo_url']?.toString());
          _rating = (vendor['rating'] is num)
              ? (vendor['rating'] as num).toDouble()
              : (double.tryParse(vendor['rating']?.toString() ?? '') ?? 0);
          _reviewsCount = (vendor['reviews_count'] is num)
              ? (vendor['reviews_count'] as num).toInt()
              : (int.tryParse(vendor['reviews_count']?.toString() ?? '') ?? 0);
          _products = rawProducts
              .whereType<Map>()
              .map((item) => MarketplaceItem.fromJson(Map<String, dynamic>.from(item)))
              .toList();
          _services = rawServices
              .whereType<Map>()
              .map((item) => MarketplaceItem.fromJson(Map<String, dynamic>.from(item)))
              .toList();
          _loading = false;
        });
        return;
      }
      await _loadFallbackFromSearch();
    } on ApiException catch (e) {
      if (_storeName.isNotEmpty) {
        await _loadFallbackFromSearch();
        return;
      }
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (_storeName.isNotEmpty) {
        await _loadFallbackFromSearch();
        return;
      }
      if (!mounted) return;
      setState(() {
        _error = 'تعذر تحميل بيانات المتجر.';
        _loading = false;
      });
    }
  }

  Future<void> _loadFallbackFromSearch() async {
    try {
      final query = Uri.encodeQueryComponent(_storeName);
      final payload = await _api.get('${AppConstants.customerSearchPath}?q=$query&limit=50');
      final list = payload['data'] is List ? payload['data'] as List : const [];
      final items = list
          .whereType<Map>()
          .map((raw) => MarketplaceItem.fromJson(Map<String, dynamic>.from(raw)))
          .where((item) =>
              !item.isVendor &&
              (_storeName.isEmpty || (item.vendorName?.toLowerCase() == _storeName.toLowerCase())))
          .toList();

      if (!mounted) return;
      setState(() {
        _products = items.where((item) => item.isProduct).toList();
        _services = items.where((item) => item.isService).toList();
        final rated = items.where((item) => (item.rating ?? 0) > 0).toList();
        if (rated.isNotEmpty) {
          _rating = rated.fold<double>(0, (sum, item) => sum + (item.rating ?? 0)) / rated.length;
        }
        _reviewsCount = items.fold<int>(0, (sum, item) => sum + item.reviewsCount);
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'تعذر تحميل منتجات وخدمات المتجر.';
        _loading = false;
      });
    }
  }

  List<MarketplaceItem> get _filteredItems {
    List<MarketplaceItem> base;
    if (_selectedTab == 'products') {
      base = _products;
    } else if (_selectedTab == 'services') {
      base = _services;
    } else {
      base = [..._products, ..._services];
    }

    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return base;
    return base.where((item) {
      return item.name.toLowerCase().contains(q) ||
          (item.categoryName?.toLowerCase().contains(q) ?? false) ||
          (item.description?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final title = _storeName.isNotEmpty ? _storeName : AppLocalizations.translate('متجر معتمد');
    final items = _filteredItems;

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19, color: _darkInk),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontFamily: 'Cairo',
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: _darkInk,
          ),
        ),
        actions: [
          if (widget.vendorId > 0)
            IconButton(
              tooltip: 'مراسلة المتجر',
              onPressed: () => Navigator.of(context).pushNamed(
                AppRoutes.chat,
                arguments: {'vendorId': widget.vendorId},
              ),
              icon: const Icon(Icons.chat_bubble_outline_rounded, color: _vibrantOrange),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: _loading
          ? AppLoadingState(message: AppLocalizations.translate('جارٍ تحميل المتجر...'))
          : _error != null
              ? AppErrorState(message: _error!, onRetry: _loadStore)
              : RefreshIndicator(
                  color: _vibrantOrange,
                  onRefresh: _loadStore,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                    children: [
                      // Store Header Card
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: _softPeach,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: _vibrantOrange.withOpacity(0.18)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 28,
                                  backgroundColor: _vibrantOrange,
                                  backgroundImage: (_logoUrl != null && _logoUrl!.isNotEmpty)
                                      ? NetworkImage(_logoUrl!)
                                      : null,
                                  child: (_logoUrl == null || _logoUrl!.isEmpty)
                                      ? const Icon(Icons.storefront_rounded, color: Colors.white, size: 28)
                                      : null,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        title,
                                        style: const TextStyle(
                                          fontFamily: 'Cairo',
                                          fontWeight: FontWeight.w800,
                                          fontSize: 18,
                                          color: _darkInk,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        children: [
                                          _StoreBadge(
                                            icon: Icons.verified_rounded,
                                            label: 'تاجر معتمد في AurexSafe',
                                            color: const Color(0xFF16A34A),
                                          ),
                                          if (_businessType.isNotEmpty)
                                            _StoreBadge(
                                              icon: Icons.category_outlined,
                                              label: _businessType,
                                              color: _vibrantOrange,
                                            ),
                                          if (_rating > 0)
                                            _StoreBadge(
                                              icon: Icons.star_rounded,
                                              label: '${_rating.toStringAsFixed(1)} ($_reviewsCount)',
                                              color: const Color(0xFFD97706),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (_description.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Text(
                                _description,
                                style: const TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 13,
                                  height: 1.5,
                                  color: Color(0xFF4B5563),
                                ),
                              ),
                            ],
                            if (widget.vendorId > 0) ...[
                              const SizedBox(height: 14),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () => Navigator.of(context).pushNamed(
                                    AppRoutes.chat,
                                    arguments: {'vendorId': widget.vendorId},
                                  ),
                                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                                  label: const Text('تواصل مع المتجر مباشرة'),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      // Store Search Input
                      TextField(
                        controller: _searchController,
                        onChanged: (value) => setState(() => _searchQuery = value),
                        decoration: InputDecoration(
                          hintText: 'ابحث داخل منتجات وخدمات المتجر...',
                          prefixIcon: const Icon(Icons.search_rounded, color: _vibrantOrange),
                          suffixIcon: _searchQuery.isEmpty
                              ? null
                              : IconButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                  icon: const Icon(Icons.close_rounded, size: 18),
                                ),
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                          ),
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Tabs: All / Products / Services
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _FilterTabChip(
                              label: 'الكل (${_products.length + _services.length})',
                              selected: _selectedTab == 'all',
                              onTap: () => setState(() => _selectedTab = 'all'),
                            ),
                            const SizedBox(width: 8),
                            _FilterTabChip(
                              label: 'المنتجات (${_products.length})',
                              selected: _selectedTab == 'products',
                              onTap: () => setState(() => _selectedTab = 'products'),
                            ),
                            const SizedBox(width: 8),
                            _FilterTabChip(
                              label: 'الخدمات (${_services.length})',
                              selected: _selectedTab == 'services',
                              onTap: () => setState(() => _selectedTab = 'services'),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      if (items.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 42),
                          child: AppEmptyState(
                            message: 'لا توجد عناصر مطابقة في هذا المتجر حاليًا.',
                            icon: Icons.store_mall_directory_outlined,
                          ),
                        )
                      else
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: items.length,
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            mainAxisExtent: 236,
                          ),
                          itemBuilder: (context, index) {
                            final item = items[index];
                            return CatalogCard(
                              item: item,
                              onTap: () => Navigator.of(context).pushNamed(
                                item.isService ? AppRoutes.serviceDetails : AppRoutes.productDetails,
                                arguments: item,
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
    );
  }
}

class _StoreBadge extends StatelessWidget {
  const _StoreBadge({required this.icon, required this.label, required this.color});
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterTabChip extends StatelessWidget {
  const _FilterTabChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const vibrantOrange = Color(0xFFFF6600);
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? vibrantOrange : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? vibrantOrange : const Color(0xFFE5E7EB)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: selected ? Colors.white : const Color(0xFF374151),
          ),
        ),
      ),
    );
  }
}
