import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../../../models/marketplace_item.dart';
import '../../home/widgets/catalog_card.dart';
import '../../vendor_store/screens/vendor_store_screen.dart';
import '../controllers/product_details_controller.dart';
import '../models/product_details.dart';
import '../models/product_variant.dart';
import '../widgets/product_3d_viewer.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/app_async_state.dart';

class ProductDetailsScreen extends StatefulWidget {
  const ProductDetailsScreen({super.key, required this.productId});

  final int productId;

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  late final ProductDetailsController _controller;
  final PageController _pageController = PageController();

  @override
  void initState() {
    super.initState();
    _controller = ProductDetailsController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load(widget.productId));
  }

  @override
  void dispose() {
    _pageController.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _addToCart() async {
    final added = await _controller.addToCart();
    if (!mounted || !added) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_controller.actionMessage ?? AppLocalizations.translateEnglish('Product added to cart.')),
        backgroundColor: const Color(0xFF111111),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
        action: SnackBarAction(
          label: AppLocalizations.translateEnglish('VIEW CART'),
          textColor: const Color(0xFFE99A32),
          onPressed: () => Navigator.of(context).pushNamed(AppRoutes.cart),
        ),
      ),
    );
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
            elevation: 0,
            surfaceTintColor: Colors.transparent,
            leading: IconButton(
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_ios_new, size: 20),
            ),
            title: Text(
              AppLocalizations.translateEnglish('Product Details'),
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF111111),
              ),
            ),
            actions: [
              IconButton(
                onPressed: _controller.product == null
                    ? null
                    : () async {
                        final product = _controller.product!;
                        final shareText =
                            '${product.name} — ${product.price.toStringAsFixed(2)} ${product.currency} | ${AppConstants.appName}';
                        await Clipboard.setData(ClipboardData(text: shareText));
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              AppLocalizations.translate('تم نسخ تفاصيل المنتج للمشاركة.'),
                            ),
                          ),
                        );
                      },
                tooltip: AppLocalizations.translate('مشاركة'),
                icon: const Icon(Icons.share_outlined, size: 22),
              ),
              IconButton(
                onPressed: _controller.toggleFavorite,
                tooltip: _controller.product?.isFavorite == true ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
                icon: Icon(
                  _controller.product?.isFavorite == true ? Icons.favorite : Icons.favorite_border,
                  color: const Color(0xFFFF6600),
                  size: 22,
                ),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: _buildBody(context),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_controller.status == ProductDetailsStatus.loading) {
      return AppLoadingState(message: AppLocalizations.translate('جارٍ تحميل تفاصيل المنتج...'));
    }
    if (_controller.status == ProductDetailsStatus.error) {
      return AppErrorState(
        message: _controller.errorMessage ?? AppLocalizations.translateEnglish('Product could not be loaded.'),
        onRetry: () => _controller.load(widget.productId),
      );
    }
    if (_controller.product == null) {
      return AppEmptyState(
        message: AppLocalizations.translate('تفاصيل المنتج غير متاحة.'),
        icon: Icons.inventory_2_outlined,
      );
    }

    final product = _controller.product!;
    return Column(
      children: [
        Expanded(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _Gallery(product: product, controller: _pageController)),
              if (product.has3dModel)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Product3DViewer(
                        modelUrl: product.model3dUrl!,
                        fallbackImageUrl: product.images.isNotEmpty ? product.images.first : null,
                      ),
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: _ProductSummary(
                  product: product,
                  selectedVariant: _controller.selectedVariant,
                  onReviews: () => Navigator.of(context).pushNamed(
                    AppRoutes.reviews,
                    arguments: {'type': 'product', 'itemId': product.id},
                  ),
                ),
              ),
              SliverToBoxAdapter(child: _VendorCard(product: product)),
              SliverToBoxAdapter(
                child: _VariantSelector(
                  variants: product.variants,
                  selected: _controller.selectedVariant,
                  onChanged: _controller.selectVariant,
                ),
              ),
              SliverToBoxAdapter(child: _StockBanner(availableStock: _controller.availableStock)),
              SliverToBoxAdapter(child: _DescriptionSection(product: product)),
              SliverToBoxAdapter(child: _SpecificationsSection(product: product)),
              SliverToBoxAdapter(
                child: _QuantitySelector(
                  quantity: _controller.quantity,
                  canIncrease: _controller.canIncrease,
                  onDecrease: _controller.decrement,
                  onIncrease: _controller.increment,
                ),
              ),
              if (product.relatedProducts.isNotEmpty)
                SliverToBoxAdapter(
                  child: _RelatedProducts(
                    items: product.relatedProducts,
                    onTap: (item) => Navigator.of(context).pushNamed(
                      AppRoutes.productDetails,
                      arguments: item,
                    ),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 30)),
            ],
          ),
        ),
        _ActionBar(
          enabled: _controller.availableStock > 0,
          loading: _controller.actionLoading,
          quantity: _controller.quantity,
          canIncrease: _controller.canIncrease,
          onDecrease: _controller.decrement,
          onIncrease: _controller.increment,
          onBuyNow: () => Navigator.of(context).pushNamed(
            AppRoutes.checkout,
            arguments: {'productId': product.id, 'quantity': _controller.quantity},
          ),
          onAddToCart: _addToCart,
        ),
      ],
    );
  }
}

class _Gallery extends StatelessWidget {
  const _Gallery({required this.product, required this.controller});

  final ProductDetails product;
  final PageController controller;

  @override
  Widget build(BuildContext context) {
    final images = product.images.isEmpty ? [''] : product.images;
    return Container(
      height: 300,
      width: double.infinity,
      color: Colors.white,
      child: PageView.builder(
        controller: controller,
        itemCount: images.length,
        itemBuilder: (context, index) {
          final image = images[index];
          return image.isEmpty
              ? const _ProductImageFallback()
              : Image.network(
                  image,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const _ProductImageFallback(),
                );
        },
      ),
    );
  }
}

class _ProductImageFallback extends StatelessWidget {
  const _ProductImageFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      child: const Center(
        child: Icon(Icons.inventory_2_outlined, size: 80, color: Color(0xFFE85D04)),
      ),
    );
  }
}

class _ProductSummary extends StatelessWidget {
  const _ProductSummary({required this.product, required this.selectedVariant, required this.onReviews});

  final ProductDetails product;
  final ProductVariant? selectedVariant;
  final VoidCallback onReviews;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            product.name,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Color(0xFF111111),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                '${(selectedVariant?.price ?? product.price).toStringAsFixed(2)} ${product.currency}',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFE85D04),
                ),
              ),
              if (product.hasPromotion && selectedVariant == null) ...[
                const SizedBox(width: 10),
                Text(
                  '${product.compareAtPrice!.toStringAsFixed(2)} ${product.currency}',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    decoration: TextDecoration.lineThrough,
                    color: Color(0xFF777777),
                    fontSize: 13,
                  ),
                ),
              ],
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFE99A32).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.star_rounded, size: 18, color: Color(0xFFE99A32)),
                    const SizedBox(width: 4),
                    InkWell(
                      onTap: onReviews,
                      child: Text(
                        '${product.rating.toStringAsFixed(1)} (${product.reviewsCount})',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: Color(0xFF111111),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VendorCard extends StatelessWidget {
  const _VendorCard({required this.product});

  final ProductDetails product;

  void _openStore(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VendorStoreScreen(
          vendorId: product.vendorId,
          initialVendorName: product.vendorName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openStore(context),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              const CircleAvatar(
                backgroundColor: Color(0xFFE85D04),
                child: Icon(Icons.storefront_outlined, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  product.vendorName,
                  style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
              TextButton(
                onPressed: () => _openStore(context),
                style: TextButton.styleFrom(foregroundColor: const Color(0xFFE85D04)),
                child: Text(AppLocalizations.translateEnglish("View Store")),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StockBanner extends StatelessWidget {
  const _StockBanner({required this.availableStock});

  final int availableStock;

  @override
  Widget build(BuildContext context) {
    final isInStock = availableStock > 0;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isInStock ? Colors.green.withOpacity(0.08) : Colors.red.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isInStock ? Colors.green.withOpacity(0.2) : Colors.red.withOpacity(0.2),
        ),
      ),
      child: Row(
        children: [
          Icon(
            isInStock ? Icons.check_circle_rounded : Icons.cancel_rounded,
            size: 20,
            color: isInStock ? Colors.green[700] : Colors.red[700],
          ),
          const SizedBox(width: 10),
          Text(
            AppLocalizations.translateEnglish(isInStock ? 'In Stock' : 'Out of Stock'),
            style: TextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w700,
              color: isInStock ? Colors.green[700] : Colors.red[700],
            ),
          ),
          const Spacer(),
          if (isInStock)
            Text(
              AppLocalizations.stockRemaining(availableStock),
              style: TextStyle(fontFamily: 'Poppins', color: Colors.green[700], fontWeight: FontWeight.w600),
            ),
        ],
      ),
    );
  }
}

class _DescriptionSection extends StatelessWidget {
  const _DescriptionSection({required this.product});

  final ProductDetails product;

  @override
  Widget build(BuildContext context) {
    return _Section(
      title: AppLocalizations.translateEnglish("Description"),
      child: Text(
        product.description.isEmpty
            ? AppLocalizations.translateEnglish('No description available.')
            : product.description,
        style: const TextStyle(fontFamily: 'Poppins', height: 1.6, color: Color(0xFF777777)),
      ),
    );
  }
}

class _SpecificationsSection extends StatelessWidget {
  const _SpecificationsSection({required this.product});

  final ProductDetails product;

  @override
  Widget build(BuildContext context) {
    if (product.specifications.isEmpty) return const SizedBox.shrink();
    return _Section(
      title: AppLocalizations.translateEnglish("Specifications"),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Column(
          children: product.specifications.entries
              .map(
                (entry) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                          child:
                              Text(entry.key, style: const TextStyle(fontFamily: 'Poppins', color: Color(0xFF777777)))),
                      Text(entry.value.toString(),
                          style: const TextStyle(
                              fontFamily: 'Poppins', fontWeight: FontWeight.w600, color: Color(0xFF111111))),
                    ],
                  ),
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontFamily: 'Poppins', fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF111111))),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _QuantitySelector extends StatelessWidget {
  const _QuantitySelector({
    required this.quantity,
    required this.canIncrease,
    required this.onDecrease,
    required this.onIncrease,
  });

  final int quantity;
  final bool canIncrease;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        children: [
          Text(
            AppLocalizations.translateEnglish('Quantity'),
            style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 15),
          ),
          const Spacer(),
          IconButton(
            onPressed: quantity > 1 ? onDecrease : null,
            icon: const Icon(Icons.remove_circle_outline, color: Color(0xFFE85D04)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Text(
              '$quantity',
              style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 18),
            ),
          ),
          IconButton(
            onPressed: canIncrease ? onIncrease : null,
            icon: const Icon(Icons.add_circle_outline, color: Color(0xFFE85D04)),
          ),
        ],
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.enabled,
    required this.loading,
    required this.quantity,
    required this.canIncrease,
    required this.onDecrease,
    required this.onIncrease,
    required this.onBuyNow,
    required this.onAddToCart,
  });

  final bool enabled;
  final bool loading;
  final int quantity;
  final bool canIncrease;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;
  final VoidCallback onBuyNow;
  final VoidCallback onAddToCart;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF161618),
            borderRadius: BorderRadius.circular(40),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.18),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: Colors.white.withOpacity(0.45), width: 1.3),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: quantity > 1 ? onDecrease : null,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        child: Icon(Icons.remove, color: Colors.white, size: 18),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        '$quantity',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: canIncrease ? onIncrease : null,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        child: Icon(Icons.add, color: Colors.white, size: 18),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: enabled && !loading ? onAddToCart : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6600),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(48),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  ),
                  child: loading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Text(
                          AppLocalizations.translateEnglish("Add to Cart"),
                          style: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w800, fontSize: 15),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RelatedProducts extends StatelessWidget {
  const _RelatedProducts({required this.items, required this.onTap});

  final List<MarketplaceItem> items;
  final ValueChanged<MarketplaceItem> onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
          child: Text(
            AppLocalizations.translateEnglish('Related Products'),
            style: const TextStyle(fontFamily: 'Poppins', fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
        SizedBox(
          height: 250,
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            itemBuilder: (_, index) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: CatalogCard(item: items[index], onTap: () => onTap(items[index])),
            ),
          ),
        ),
      ],
    );
  }
}

class _VariantSelector extends StatelessWidget {
  const _VariantSelector({required this.variants, required this.selected, required this.onChanged});

  final List<ProductVariant> variants;
  final ProductVariant? selected;
  final ValueChanged<ProductVariant?> onChanged;

  @override
  Widget build(BuildContext context) {
    if (variants.isEmpty) return const SizedBox.shrink();
    return _Section(
      title: 'اختر الخيار',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final variant in variants)
            ChoiceChip(
              label: Text('${variant.name}: ${variant.value}'),
              selected: selected?.id == variant.id,
              onSelected: variant.inStock ? (_) => onChanged(variant) : null,
              avatar: variant.inStock ? null : const Icon(Icons.block, size: 16),
              selectedColor: const Color(0xFFE85D04).withOpacity(0.18),
              backgroundColor: Colors.white,
              labelStyle: TextStyle(
                fontFamily: 'Poppins',
                color: selected?.id == variant.id ? const Color(0xFFE85D04) : const Color(0xFF111111),
                fontWeight: selected?.id == variant.id ? FontWeight.w700 : FontWeight.normal,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: selected?.id == variant.id ? const Color(0xFFE85D04) : const Color(0xFFE5E7EB),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
