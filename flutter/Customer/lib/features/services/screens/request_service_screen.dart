import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../controllers/request_service_controller.dart';
import '../models/service_model.dart';

import '../../../core/localization/app_localizations.dart';

class RequestServiceScreen extends StatefulWidget {
  const RequestServiceScreen({super.key, required this.serviceId, this.controller});

  final int serviceId;
  final RequestServiceController? controller;

  @override
  State<RequestServiceScreen> createState() => _RequestServiceScreenState();
}

class _RequestServiceScreenState extends State<RequestServiceScreen> {
  late final RequestServiceController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? RequestServiceController(serviceId: widget.serviceId);
    _ownsController = widget.controller == null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load());
  }

  @override
  void dispose() {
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
          title: Text(
            AppLocalizations.translate("طلب الخدمة"),
            style: const TextStyle(
                fontFamily: 'Poppins', fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF111111)),
          ),
        ),
        body: _buildBody(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_controller.isLoading && _controller.serviceDetails == null) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFFE85D04)));
    }
    if (_controller.serviceDetails == null) {
      return _ErrorState(message: _controller.errorMessage ?? 'تعذر تحميل بيانات الخدمة.', onRetry: _controller.load);
    }

    final service = _controller.serviceDetails!;
    return Directionality(
      textDirection: Directionality.of(context),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 34),
        children: [
          _ServiceMiniCard(service: service),
          const SizedBox(height: 14),
          _SectionCard(
            title: AppLocalizations.translate("صف طلبك بالتفصيل"),
            icon: Icons.description_outlined,
            child: TextField(
              controller: _controller.detailsController,
              minLines: 5,
              maxLines: 8,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
              decoration: InputDecoration(
                hintText: AppLocalizations.translate(
                    "مثال: أحتاج إلى تركيب أربع كاميرات في الطابق الأول مع تمديد الأسلاك وربطها بالجهاز الرئيسي."),
                hintStyle: const TextStyle(color: Color(0xFF777777), fontFamily: 'Poppins', fontSize: 13),
                alignLabelWithHint: true,
                filled: true,
                fillColor: const Color(0xFFF8F9FA),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: const BorderSide(color: Color(0xFFE85D04), width: 1.5)),
              ),
            ),
          ),
          const SizedBox(height: 14),
          _SectionCard(
            title: AppLocalizations.translate("موعد التنفيذ المفضل"),
            icon: Icons.calendar_month_outlined,
            child: Column(
              children: [
                InkWell(
                  onTap: () => _pickDate(context),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                        color: const Color(0xFFF8F9FA),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE5E7EB))),
                    child: Row(children: [
                      const Icon(Icons.event_outlined, color: Color(0xFFE85D04)),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text(
                              _controller.selectedDate == null
                                  ? 'اختر تاريخًا مناسبًا (اختياري)'
                                  : _formatDate(_controller.selectedDate!),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600, fontFamily: 'Poppins', fontSize: 13))),
                      const Icon(Icons.chevron_left_rounded, color: Color(0xFF777777))
                    ]),
                  ),
                ),
                if (service.availableTimeSlots.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const Align(
                      alignment: Alignment.centerRight,
                      child: Text('الفترة المناسبة',
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontFamily: 'Poppins',
                              fontSize: 13,
                              color: Color(0xFF111111)))),
                  const SizedBox(height: 8),
                  Align(
                      alignment: Alignment.centerRight,
                      child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: service.availableTimeSlots
                              .map((slot) => ChoiceChip(
                                  label: Text(slot, style: const TextStyle(fontFamily: 'Poppins')),
                                  selected: _controller.selectedTimeSlot == slot,
                                  onSelected: (_) => _controller.setTimeSlot(slot),
                                  selectedColor: const Color(0xFFE85D04),
                                  backgroundColor: Colors.white,
                                  labelStyle: TextStyle(
                                    color:
                                        _controller.selectedTimeSlot == slot ? Colors.white : const Color(0xFF111111),
                                    fontFamily: 'Poppins',
                                    fontWeight: FontWeight.w600,
                                  ),
                                  side: BorderSide(
                                      color: _controller.selectedTimeSlot == slot
                                          ? const Color(0xFFE85D04)
                                          : const Color(0xFFE5E7EB)),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))))
                              .toList())),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          _CoverageCard(service: service),
          if (_controller.errorMessage != null) ...[
            const SizedBox(height: 12),
            _InlineError(message: _controller.errorMessage!),
          ],
          const SizedBox(height: 20),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              backgroundColor: const Color(0xFFE85D04),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: _controller.isSubmitting ? null : () => _submit(context),
            icon: _controller.isSubmitting
                ? const SizedBox(
                    width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.send_outlined, size: 18),
            label: Text(
              _controller.isSubmitting ? 'جارٍ إرسال الطلب...' : 'إرسال طلب الخدمة',
              style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDate(BuildContext context) async {
    final now = DateTime.now();
    final date = await showDatePicker(
        context: context,
        firstDate: DateTime(now.year, now.month, now.day),
        lastDate: now.add(const Duration(days: 180)),
        initialDate: _controller.selectedDate ?? now,
        helpText: 'اختر تاريخ تنفيذ الخدمة');
    if (date != null) _controller.setDate(date);
  }

  Future<void> _submit(BuildContext context) async {
    final request = await _controller.submit();
    if (!mounted || request == null) return;
    Navigator.of(context).pushReplacementNamed(AppRoutes.serviceRequestTracking, arguments: request.id);
  }
}

class _ServiceMiniCard extends StatelessWidget {
  const _ServiceMiniCard({required this.service});

  final ServiceModel service;

  @override
  Widget build(BuildContext context) {
    final image = service.primaryImage;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: image == null
                ? Container(
                    width: 75,
                    height: 75,
                    color: const Color(0xFFF8F9FA),
                    child: const Icon(Icons.handyman_outlined, color: Color(0xFFE85D04), size: 34),
                  )
                : Image.network(
                    image,
                    width: 75,
                    height: 75,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 75,
                      height: 75,
                      color: const Color(0xFFF8F9FA),
                      child: const Icon(Icons.handyman_outlined, color: Color(0xFFE85D04), size: 34),
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(service.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, color: Color(0xFF111111), fontFamily: 'Poppins', fontSize: 14)),
                const SizedBox(height: 4),
                Text(service.vendorName,
                    style: const TextStyle(fontSize: 12, color: Color(0xFF777777), fontFamily: 'Poppins')),
                const SizedBox(height: 6),
                Text('${service.price.toStringAsFixed(0)} ${service.currency} / ${service.priceUnit}',
                    style: const TextStyle(
                        color: Color(0xFFE85D04), fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontSize: 14)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CoverageCard extends StatelessWidget {
  const _CoverageCard({required this.service});

  final ServiceModel service;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: AppLocalizations.translate("مكان تقديم الخدمة"),
      icon: Icons.location_on_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('مناطق التغطية المتاحة لدى التاجر:',
              style: TextStyle(fontSize: 12, color: Color(0xFF777777), fontFamily: 'Poppins')),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: service.coverageAreas
                .map((area) => Chip(
                      label: Text(area, style: const TextStyle(fontFamily: 'Poppins', fontSize: 12)),
                      backgroundColor: const Color(0xFFF8F9FA),
                      side: const BorderSide(color: Color(0xFFE5E7EB)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ))
                .toList(),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.icon, required this.child});

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, color: const Color(0xFFE85D04), size: 22),
            const SizedBox(width: 10),
            Text(title,
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 15, color: Color(0xFF111111), fontFamily: 'Poppins'))
          ]),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: Colors.red.withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.red.withOpacity(0.2))),
      child: Text(message, style: const TextStyle(color: Colors.red, fontFamily: 'Poppins', fontSize: 12)),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 54, color: Color(0xFF777777)),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Poppins')),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: onRetry,
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE85D04), foregroundColor: Colors.white),
              child: Text(AppLocalizations.translate("إعادة المحاولة"), style: const TextStyle(fontFamily: 'Poppins')),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, "0")}/${date.month.toString().padLeft(2, "0")}/${date.year}';
