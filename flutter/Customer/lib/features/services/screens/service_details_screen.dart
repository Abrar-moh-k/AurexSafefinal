import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../../vendor_store/screens/vendor_store_screen.dart';
import '../controllers/service_details_controller.dart';
import '../models/service_model.dart';

import '../../../core/localization/app_localizations.dart';

class ServiceDetailsScreen extends StatefulWidget {
  const ServiceDetailsScreen({super.key, required this.serviceId, this.controller});

  final int serviceId;
  final ServiceDetailsController? controller;

  @override
  State<ServiceDetailsScreen> createState() => _ServiceDetailsScreenState();
}

class _ServiceDetailsScreenState extends State<ServiceDetailsScreen> {
  late final ServiceDetailsController _controller;
  late final bool _ownsController;
  final PageController _pageController = PageController();

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? ServiceDetailsController();
    _ownsController = widget.controller == null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load(widget.serviceId));
  }

  @override
  void dispose() {
    _pageController.dispose();
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => Scaffold(
        backgroundColor: const Color(0xFFF8F9FA),
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19, color: Color(0xFF111111)),
          ),
          title: const Text('تفاصيل الخدمة',
              style: TextStyle(
                  fontFamily: 'Poppins', fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF111111))),
          actions: [
            IconButton(
              onPressed: _controller.serviceDetails == null
                  ? null
                  : () async {
                      final s = _controller.serviceDetails!;
                      await Clipboard.setData(
                        ClipboardData(text: '${s.name} — ${s.price.toStringAsFixed(2)} ${s.currency} | ${AppConstants.appName}'),
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم نسخ تفاصيل الخدمة للمشاركة.')),
                      );
                    },
              icon: const Icon(Icons.share_outlined, color: Color(0xFF111111)),
            ),
            IconButton(
                onPressed: _controller.toggleFavorite,
                tooltip: _controller.serviceDetails?.isFavorite == true ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
                icon: Icon(
                    _controller.serviceDetails?.isFavorite == true
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: const Color(0xFFE85D04))),
            const SizedBox(width: 4),
          ],
        ),
        body: _buildBody(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_controller.status == ServiceDetailsStatus.loading || _controller.serviceDetails == null) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFFE85D04)));
    }
    if (_controller.status == ServiceDetailsStatus.error) {
      return _ErrorState(
          message: _controller.errorMessage ?? 'تعذر تحميل الخدمة.', onRetry: () => _controller.load(widget.serviceId));
    }

    final service = _controller.serviceDetails!;
    return Directionality(
      textDirection: Directionality.of(context),
      child: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _Gallery(service: service, controller: _pageController)),
                SliverToBoxAdapter(
                    child: _ServiceSummary(
                        service: service,
                        onReviews: () => Navigator.of(context)
                            .pushNamed(AppRoutes.reviews, arguments: {'type': 'service', 'itemId': service.id}))),
                SliverToBoxAdapter(child: _VendorCard(service: service)),
                SliverToBoxAdapter(child: _AvailabilityBanner(service: service)),
                SliverToBoxAdapter(
                    child: _TextSection(
                        title: AppLocalizations.translate("الوصف"),
                        icon: Icons.description_outlined,
                        text: service.description)),
                if (service.inclusions.isNotEmpty) SliverToBoxAdapter(child: _Inclusions(service: service)),
                SliverToBoxAdapter(child: _ServiceFacts(service: service)),
                if (service.coverageAreas.isNotEmpty)
                  SliverToBoxAdapter(
                      child: _ChipsSection(
                          title: AppLocalizations.translate("مناطق التغطية"),
                          values: service.coverageAreas,
                          icon: Icons.location_on_outlined)),
                if (service.availableTimeSlots.isNotEmpty)
                  SliverToBoxAdapter(
                      child: _ChipsSection(
                          title: AppLocalizations.translate("المواعيد المتاحة"),
                          values: service.availableTimeSlots,
                          icon: Icons.schedule_outlined)),
                if (service.relatedServices.isNotEmpty)
                  SliverToBoxAdapter(
                      child: _RelatedServices(
                          services: service.relatedServices,
                          onTap: (id) => Navigator.of(context).pushNamed(AppRoutes.serviceDetails, arguments: id))),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
          ),
          _ActionBar(
            enabled: service.isAvailable,
            onRequest: () => Navigator.of(context).pushNamed(AppRoutes.requestService, arguments: service.id),
            onChat: () =>
                Navigator.of(context).pushNamed(AppRoutes.chat, arguments: {'vendorId': service.vendor['id']}),
          ),
        ],
      ),
    );
  }
}

class _Gallery extends StatelessWidget {
  const _Gallery({required this.service, required this.controller});
  final ServiceModel service;
  final PageController controller;

  @override
  Widget build(BuildContext context) {
    final images = service.images.isEmpty ? [''] : service.images;
    return Column(
      children: [
        SizedBox(
          height: 245,
          child: PageView.builder(
            controller: controller,
            itemCount: images.length,
            itemBuilder: (_, index) => images[index].isEmpty
                ? const _ImageFallback()
                : Image.network(images[index], fit: BoxFit.cover, errorBuilder: (_, __, ___) => const _ImageFallback()),
          ),
        ),
        if (images.length > 1)
          SizedBox(
            height: 65,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              scrollDirection: Axis.horizontal,
              itemCount: images.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, index) => ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(images[index],
                    width: 74,
                    height: 46,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const _ImageFallback(small: true)),
              ),
            ),
          ),
      ],
    );
  }
}

class _ImageFallback extends StatelessWidget {
  const _ImageFallback({this.small = false});
  final bool small;
  @override
  Widget build(BuildContext context) => Container(
      color: const Color(0xFFF8F9FA),
      child: Center(child: Icon(Icons.handyman_outlined, size: small ? 24 : 78, color: const Color(0xFFE85D04))));
}

class _ServiceSummary extends StatelessWidget {
  const _ServiceSummary({required this.service, required this.onReviews});
  final ServiceModel service;
  final VoidCallback onReviews;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5E7EB)),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 2)),
          ],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(service.name,
              style: const TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF111111), fontFamily: 'Poppins')),
          const SizedBox(height: 4),
          Text(service.categoryName,
              style: const TextStyle(color: Color(0xFF777777), fontFamily: 'Poppins', fontSize: 12)),
          const SizedBox(height: 12),
          Row(children: [
            Text('${service.price.toStringAsFixed(0)} ${service.currency}',
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFFE85D04), fontFamily: 'Poppins')),
            const SizedBox(width: 6),
            Text('/ ${service.priceUnit}',
                style: const TextStyle(color: Color(0xFF777777), fontFamily: 'Poppins', fontSize: 12)),
            const Spacer(),
            const Icon(Icons.star_rounded, size: 18, color: Color(0xFFE99A32)),
            const SizedBox(width: 4),
            InkWell(
                onTap: onReviews,
                child: Text('${service.rating.toStringAsFixed(1)} (${service.reviewsCount} تقييم)',
                    style: const TextStyle(
                        decoration: TextDecoration.underline,
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        color: Color(0xFF111111)))),
          ]),
        ]),
      ),
    );
  }
}

class _VendorCard extends StatelessWidget {
  const _VendorCard({required this.service});
  final ServiceModel service;

  @override
  Widget build(BuildContext context) {
    final logo = service.vendor['logo_url']?.toString();
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Row(children: [
        logo == null || logo.isEmpty
            ? const CircleAvatar(
                backgroundColor: Color(0xFFFFF4EC), child: Icon(Icons.storefront_outlined, color: Color(0xFFE85D04)))
            : CircleAvatar(backgroundImage: NetworkImage(logo)),
        const SizedBox(width: 12),
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(service.vendorName,
              style: const TextStyle(
                  fontWeight: FontWeight.w700, fontFamily: 'Poppins', fontSize: 14, color: Color(0xFF111111))),
          const SizedBox(height: 2),
          const Text('تاجر معتمد في AurexSafe',
              style: TextStyle(fontSize: 11, color: Color(0xFF777777), fontFamily: 'Poppins'))
        ])),
        TextButton(
            onPressed: () {
              final rawId = service.vendor['id'];
              final vendorId = rawId is num ? rawId.toInt() : (int.tryParse(rawId?.toString() ?? '') ?? 0);
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => VendorStoreScreen(
                    vendorId: vendorId,
                    initialVendorName: service.vendorName,
                  ),
                ),
              );
            },
            child: Text(AppLocalizations.translate("زيارة المتجر"),
                style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, color: Color(0xFFE85D04)))),
      ]),
    );
  }
}

class _AvailabilityBanner extends StatelessWidget {
  const _AvailabilityBanner({required this.service});
  final ServiceModel service;
  @override
  Widget build(BuildContext context) {
    final available = service.isAvailable;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: (available ? Colors.green : Colors.red).withOpacity(0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: (available ? Colors.green : Colors.red).withOpacity(0.2)),
      ),
      child: Row(children: [
        Icon(available ? Icons.check_circle_rounded : Icons.cancel_rounded,
            size: 20, color: available ? Colors.green : Colors.red),
        const SizedBox(width: 10),
        Text(available ? 'الخدمة متاحة' : 'الخدمة غير متاحة',
            style: TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                color: available ? Colors.green : Colors.red,
                fontSize: 13)),
        const Spacer(),
        if (available)
          const Text('يمكنك إرسال طلب الآن',
              style: TextStyle(fontSize: 11, fontFamily: 'Poppins', color: Color(0xFF777777)))
      ]),
    );
  }
}

class _TextSection extends StatelessWidget {
  const _TextSection({required this.title, required this.icon, required this.text});
  final String title;
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => _Section(
      title: title,
      icon: icon,
      child: Text(text.isEmpty ? AppLocalizations.translate('لا يوجد وصف متاح.') : text,
          style: const TextStyle(height: 1.6, color: Color(0xFF777777), fontFamily: 'Poppins', fontSize: 13)));
}

class _Inclusions extends StatelessWidget {
  const _Inclusions({required this.service});
  final ServiceModel service;
  @override
  Widget build(BuildContext context) => _Section(
      title: AppLocalizations.translate("ماذا تشمل الخدمة؟"),
      icon: Icons.verified_outlined,
      child: Wrap(
          spacing: 10,
          runSpacing: 10,
          children: service.inclusions
              .map((item) => SizedBox(
                  width: MediaQuery.of(context).size.width / 2 - 25,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.check_circle_rounded, size: 18, color: Color(0xFFE85D04)),
                    const SizedBox(width: 6),
                    Expanded(
                        child: Text(item,
                            style: const TextStyle(fontSize: 12, fontFamily: 'Poppins', color: Color(0xFF111111))))
                  ])))
              .toList()));
}

class _ServiceFacts extends StatelessWidget {
  const _ServiceFacts({required this.service});
  final ServiceModel service;
  @override
  Widget build(BuildContext context) => _Section(
      title: AppLocalizations.translate("بيانات التنفيذ"),
      icon: Icons.tune_outlined,
      child: Row(children: [
        Expanded(
            child: _Fact(
                icon: Icons.schedule_rounded, label: 'المدة المتوقعة', value: _duration(service.durationMinutes))),
        const SizedBox(width: 10),
        Expanded(
            child: _Fact(
                icon: Icons.shield_outlined,
                label: 'الضمان',
                value: service.warrantyMonths == null ? 'حسب الخدمة' : '${service.warrantyMonths} شهر'))
      ]));
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: const Color(0xFFF8F9FA),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E7EB))),
      child: Row(children: [
        Icon(icon, color: const Color(0xFFE85D04), size: 20),
        const SizedBox(width: 10),
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF777777), fontFamily: 'Poppins')),
          const SizedBox(height: 2),
          Text(value,
              style: const TextStyle(
                  fontWeight: FontWeight.w700, fontSize: 12, fontFamily: 'Poppins', color: Color(0xFF111111)))
        ]))
      ]));
}

class _ChipsSection extends StatelessWidget {
  const _ChipsSection({required this.title, required this.values, required this.icon});
  final String title;
  final List<String> values;
  final IconData icon;
  @override
  Widget build(BuildContext context) => _Section(
      title: title,
      icon: icon,
      child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: values
              .map((value) => Chip(
                  label: Text(value, style: const TextStyle(fontFamily: 'Poppins', fontSize: 12)),
                  avatar: const Icon(Icons.check_rounded, size: 14, color: Color(0xFFE85D04)),
                  backgroundColor: const Color(0xFFF8F9FA),
                  side: const BorderSide(color: Color(0xFFE5E7EB)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))))
              .toList()));
}

class _RelatedServices extends StatelessWidget {
  const _RelatedServices({required this.services, required this.onTap});

  final List<ServiceModel> services;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
          child: Text('خدمات مشابهة',
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w700, fontFamily: 'Poppins', color: Color(0xFF111111))),
        ),
        SizedBox(
          height: 220,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: services.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, index) {
              final service = services[index];
              return InkWell(
                onTap: () => onTap(service.id),
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 160,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                          child: SizedBox(
                            height: 105,
                            width: 160,
                            child: service.primaryImage == null
                                ? const _ImageFallback(small: true)
                                : Image.network(
                                    service.primaryImage!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const _ImageFallback(small: true),
                                  ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                service.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    fontFamily: 'Poppins',
                                    color: Color(0xFF111111)),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${service.price.toStringAsFixed(0)} ${service.currency}',
                                style: const TextStyle(
                                    color: Color(0xFFE85D04),
                                    fontWeight: FontWeight.w800,
                                    fontFamily: 'Poppins',
                                    fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.icon, required this.child});
  final String title;
  final IconData icon;
  final Widget child;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5E7EB)),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 2)),
          ],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, color: const Color(0xFFE85D04), size: 20),
            const SizedBox(width: 8),
            Text(title,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF111111), fontFamily: 'Poppins'))
          ]),
          const SizedBox(height: 12),
          child
        ]),
      ));
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.enabled, required this.onRequest, required this.onChat});

  final bool enabled;
  final VoidCallback onRequest;
  final VoidCallback onChat;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: Color(0xFFE5E7EB))),
        boxShadow: const [BoxShadow(color: Color(0x0A000000), blurRadius: 10, offset: Offset(0, -2))],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            OutlinedButton.icon(
                onPressed: onChat,
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFE85D04),
                  side: const BorderSide(color: Color(0xFFE85D04)),
                  minimumSize: const Size(110, 48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 17),
                label: Text(AppLocalizations.translate("الدردشة"),
                    style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700))),
            const SizedBox(width: 12),
            Expanded(
                child: ElevatedButton.icon(
                    onPressed: enabled ? onRequest : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE85D04),
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.calendar_month_outlined, size: 18),
                    label: Text(AppLocalizations.translate("طلب الخدمة"),
                        style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700)))),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
      child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.error_outline_rounded, size: 54, color: Colors.red),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Poppins')),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: onRetry,
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE85D04), foregroundColor: Colors.white),
              child: Text(AppLocalizations.translate("إعادة المحاولة"), style: const TextStyle(fontFamily: 'Poppins')),
            )
          ])));
}

String _duration(int? minutes) {
  if (minutes == null || minutes <= 0) return 'حسب المعاينة';
  if (minutes < 60) return '$minutes دقيقة';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return rest == 0 ? '$hours ساعة' : '$hours ساعة و$rest دقيقة';
}
