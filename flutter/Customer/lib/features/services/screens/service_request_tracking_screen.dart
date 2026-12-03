import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../controllers/service_request_tracking_controller.dart';
import '../models/service_request_model.dart';

import '../../../core/localization/app_localizations.dart';

class ServiceRequestTrackingScreen extends StatefulWidget {
  const ServiceRequestTrackingScreen({super.key, required this.requestId, this.controller});

  final int requestId;
  final ServiceRequestTrackingController? controller;

  @override
  State<ServiceRequestTrackingScreen> createState() => _ServiceRequestTrackingScreenState();
}

class _ServiceRequestTrackingScreenState extends State<ServiceRequestTrackingScreen> {
  late final ServiceRequestTrackingController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? ServiceRequestTrackingController(requestId: widget.requestId);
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
            AppLocalizations.translate("متابعة طلب الخدمة"),
            style: const TextStyle(
                fontFamily: 'Poppins', fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF111111)),
          ),
          actions: [
            IconButton(
                onPressed: _controller.isRefreshing ? null : _controller.refreshStatus,
                icon: _controller.isRefreshing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFE85D04)))
                    : const Icon(Icons.refresh_rounded, color: Color(0xFFE85D04))),
            const SizedBox(width: 4),
          ],
        ),
        body: _buildBody(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_controller.isLoading && _controller.request == null) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFFE85D04)));
    }
    if (_controller.request == null) {
      return _ErrorState(message: _controller.errorMessage ?? 'تعذر تحميل طلب الخدمة.', onRetry: _controller.load);
    }

    final request = _controller.request!;
    return Directionality(
      textDirection: Directionality.of(context),
      child: RefreshIndicator(
        color: const Color(0xFFE85D04),
        onRefresh: _controller.refreshStatus,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 34),
          children: [
            _RequestHeader(request: request),
            const SizedBox(height: 14),
            _Timeline(steps: request.statusSteps),
            const SizedBox(height: 14),
            if (request.service != null) _ServiceCard(request: request),
            if (request.service != null) const SizedBox(height: 14),
            _DescriptionCard(details: request.requestDetails),
            const SizedBox(height: 14),
            _ScheduleCard(request: request),
            const SizedBox(height: 14),
            if (request.technicianName.isNotEmpty) ...[
              _TechnicianCard(request: request),
              const SizedBox(height: 14),
            ],
            _VendorCard(
                request: request,
                onChat: () => Navigator.of(context).pushNamed(AppRoutes.chat,
                    arguments: {'vendorId': request.vendor['id'], 'serviceRequestId': request.id})),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                  child: OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).pushNamed(AppRoutes.chat,
                          arguments: {'vendorId': request.vendor['id'], 'serviceRequestId': request.id}),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFE85D04),
                        side: const BorderSide(color: Color(0xFFE85D04)),
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.chat_bubble_outline_rounded, size: 17),
                      label: Text(AppLocalizations.translate("الدردشة"),
                          style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700)))),
              const SizedBox(width: 10),
              Expanded(
                  child: OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).pushNamed(AppRoutes.complaint,
                          arguments: {'serviceRequestId': request.id, 'requestNumber': request.requestNumber}),
                      style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red),
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                      icon: const Icon(Icons.report_problem_outlined, size: 17),
                      label: Text(AppLocalizations.translate("شكوى"),
                          style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700)))),
            ]),
            if (request.canConfirmReceipt) ...[
              const SizedBox(height: 14),
              ElevatedButton.icon(
                  onPressed: _controller.isConfirming ? null : () => _confirm(context),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(50),
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  icon: _controller.isConfirming
                      ? const SizedBox(
                          width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.check_circle_outline_rounded, size: 18),
                  label: Text(AppLocalizations.translate("تأكيد استلام الخدمة"),
                      style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 15))),
              const SizedBox(height: 6),
              Center(
                  child: Text(AppLocalizations.translate('سيتم إغلاق الطلب بعد تأكيد الاستلام.'),
                      style: const TextStyle(fontSize: 11, color: Color(0xFF777777), fontFamily: 'Poppins'))),
            ],
            if (request.receivedConfirmation) const _ConfirmedBanner(),
            if (_controller.errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(_controller.errorMessage!,
                  textAlign: TextAlign.center, style: const TextStyle(color: Colors.red, fontFamily: 'Poppins'))
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _confirm(BuildContext context) async {
    final confirmed = await _controller.confirmReceipt();
    if (!mounted || !confirmed) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(AppLocalizations.translate("تم تأكيد استلام الخدمة بنجاح."),
            style: const TextStyle(fontFamily: 'Poppins'))));
  }
}

class _RequestHeader extends StatelessWidget {
  const _RequestHeader({required this.request});

  final ServiceRequestModel request;

  @override
  Widget build(BuildContext context) {
    final badgeColor = request.isCancelled ? Colors.red : const Color(0xFFE85D04);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: const Color(0xFF111111), borderRadius: BorderRadius.circular(18), boxShadow: [
        BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 10, offset: const Offset(0, 4)),
      ]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('رقم طلب الخدمة', style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 12, fontFamily: 'Poppins')),
          const SizedBox(height: 4),
          Text('#${request.requestNumber}',
              style: const TextStyle(
                  color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, fontFamily: 'Poppins')),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: badgeColor, borderRadius: BorderRadius.circular(10)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(request.isCancelled ? Icons.cancel_outlined : Icons.engineering_outlined,
                    color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Text(request.statusLabel,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontFamily: 'Poppins')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.steps});

  final List<ServiceRequestStatusStep> steps;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: AppLocalizations.translate("مراحل تنفيذ الخدمة"),
      icon: Icons.route_outlined,
      child: Column(
        children: steps.asMap().entries.map((entry) {
          final index = entry.key;
          final step = entry.value;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: step.completed || step.current ? const Color(0xFFE85D04) : const Color(0xFFE5E7EB)),
                      child: Icon(step.completed ? Icons.check_rounded : Icons.circle,
                          size: step.completed ? 16 : 8,
                          color: step.completed || step.current ? Colors.white : const Color(0xFF777777))),
                  if (index < steps.length - 1)
                    Container(
                        width: 2,
                        height: 32,
                        color: step.completed ? const Color(0xFFE85D04) : const Color(0xFFE5E7EB)),
                ],
              ),
              const SizedBox(width: 12),
              Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(step.label,
                      style: TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: step.current ? FontWeight.w700 : FontWeight.w500,
                          color: step.current ? const Color(0xFF111111) : const Color(0xFF777777)))),
            ],
          );
        }).toList(),
      ),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.request});

  final ServiceRequestModel request;

  @override
  Widget build(BuildContext context) {
    final service = request.service!;
    final image = service.primaryImage;
    return _SectionCard(
      title: AppLocalizations.translate("بيانات الخدمة"),
      icon: Icons.handyman_outlined,
      child: Column(
        children: [
          Row(
            children: [
              ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: image == null
                      ? Container(
                          width: 70,
                          height: 70,
                          color: const Color(0xFFF8F9FA),
                          child: const Icon(Icons.handyman_outlined, color: Color(0xFFE85D04)))
                      : Image.network(image,
                          width: 70,
                          height: 70,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                              width: 70,
                              height: 70,
                              color: const Color(0xFFF8F9FA),
                              child: const Icon(Icons.handyman_outlined)))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(service.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF111111),
                            fontFamily: 'Poppins',
                            fontSize: 13)),
                    const SizedBox(height: 3),
                    Text(request.vendorName,
                        style: const TextStyle(fontSize: 12, color: Color(0xFF777777), fontFamily: 'Poppins')),
                    const SizedBox(height: 4),
                    Text('${service.price.toStringAsFixed(0)} ${service.currency}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFE85D04),
                            fontFamily: 'Poppins',
                            fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 24, color: Color(0xFFE5E7EB)),
          Row(children: [
            Expanded(
                child: _Metric(
                    icon: Icons.schedule_rounded, label: 'المدة', value: _duration(request.estimatedDurationMinutes))),
            Expanded(
                child: _Metric(icon: Icons.star_rounded, label: 'التقييم', value: service.rating.toStringAsFixed(1)))
          ]),
        ],
      ),
    );
  }
}

class _DescriptionCard extends StatelessWidget {
  const _DescriptionCard({required this.details});

  final String details;

  @override
  Widget build(BuildContext context) => _SectionCard(
      title: AppLocalizations.translate("وصف الطلب"),
      icon: Icons.notes_outlined,
      child: Text(details,
          style: const TextStyle(height: 1.6, color: Color(0xFF111111), fontFamily: 'Poppins', fontSize: 13)));
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({required this.request});

  final ServiceRequestModel request;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: AppLocalizations.translate("موعد التنفيذ"),
      icon: Icons.calendar_month_outlined,
      child: Row(
        children: [
          Expanded(
              child: _Metric(
                  icon: Icons.event_outlined,
                  label: 'التاريخ',
                  value: request.scheduledDate == null ? 'سيحدد لاحقًا' : _formatDate(request.scheduledDate!))),
          Expanded(
              child: _Metric(
                  icon: Icons.access_time_outlined, label: 'الوقت', value: request.scheduledTime ?? 'سيحدد لاحقًا')),
          if (request.estimatedArrivalMinutes != null)
            Expanded(
                child: _Metric(
                    icon: Icons.timer_outlined,
                    label: 'الوصول المتوقع',
                    value: '${request.estimatedArrivalMinutes} دقيقة')),
        ],
      ),
    );
  }
}

class _TechnicianCard extends StatelessWidget {
  const _TechnicianCard({required this.request});

  final ServiceRequestModel request;

  @override
  Widget build(BuildContext context) => _SectionCard(
      title: AppLocalizations.translate("الفني المكلف"),
      icon: Icons.engineering_outlined,
      child: Row(children: [
        const CircleAvatar(
            backgroundColor: Color(0xFFFFF4EC), child: Icon(Icons.person_outline_rounded, color: Color(0xFFE85D04))),
        const SizedBox(width: 12),
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(request.technicianName,
              style: const TextStyle(fontWeight: FontWeight.w700, fontFamily: 'Poppins', fontSize: 14)),
          if (request.technician['phone'] != null)
            Text(request.technician['phone'].toString(),
                style: const TextStyle(fontSize: 12, color: Color(0xFF777777), fontFamily: 'Poppins'))
        ]))
      ]));
}

class _VendorCard extends StatelessWidget {
  const _VendorCard({required this.request, required this.onChat});

  final ServiceRequestModel request;
  final VoidCallback onChat;

  @override
  Widget build(BuildContext context) => _SectionCard(
      title: AppLocalizations.translate("بيانات التاجر"),
      icon: Icons.storefront_outlined,
      child: Row(children: [
        const CircleAvatar(
            backgroundColor: Color(0xFFFFF4EC), child: Icon(Icons.storefront_outlined, color: Color(0xFFE85D04))),
        const SizedBox(width: 12),
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(request.vendorName,
              style: const TextStyle(fontWeight: FontWeight.w700, fontFamily: 'Poppins', fontSize: 14)),
          const Text('تاجر خدمات معتمد',
              style: TextStyle(fontSize: 11, color: Color(0xFF777777), fontFamily: 'Poppins'))
        ])),
        IconButton(onPressed: onChat, icon: const Icon(Icons.chat_bubble_outline_rounded, color: Color(0xFFE85D04)))
      ]));
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: const Color(0xFFE85D04)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF777777), fontFamily: 'Poppins')),
              const SizedBox(height: 2),
              Text(value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 12, fontFamily: 'Poppins', color: Color(0xFF111111))),
            ],
          ),
        ),
      ],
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

class _ConfirmedBanner extends StatelessWidget {
  const _ConfirmedBanner();

  @override
  Widget build(BuildContext context) => Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: Colors.green.withOpacity(0.1),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.green.withOpacity(0.2))),
      child: Row(children: [
        const Icon(Icons.check_circle_rounded, color: Colors.green),
        const SizedBox(width: 10),
        Expanded(
            child: Text('تم تأكيد استلام الخدمة. شكرًا لاستخدام AurexSafe.',
                style: const TextStyle(
                    color: Colors.green, fontWeight: FontWeight.w700, fontFamily: 'Poppins', fontSize: 13)))
      ]));
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
      child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_rounded, size: 54, color: Color(0xFF777777)),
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

String _formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, "0")}/${date.month.toString().padLeft(2, "0")}/${date.year}';

String _duration(int? minutes) {
  if (minutes == null || minutes <= 0) return 'حسب الخدمة';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return hours == 0
      ? '$minutes دقيقة'
      : rest == 0
          ? '$hours ساعة'
          : '$hours ساعة و$rest د';
}
