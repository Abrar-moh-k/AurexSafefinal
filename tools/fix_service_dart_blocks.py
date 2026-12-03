from pathlib import Path
import re

root = Path('/home/ubuntu/AurexSafe-integration/flutter/lib/features/services/screens')

service_details = root / 'service_details_screen.dart'
text = service_details.read_text(encoding='utf-8')
replacement = r'''class _RelatedServices extends StatelessWidget {
  const _RelatedServices({required this.services, required this.onTap});

  final List<ServiceModel> services;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(18, 16, 18, 10),
          child: Text('خدمات مشابهة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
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
                  child: Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: Color(AppColors.border)),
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
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                service.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '${service.price.toStringAsFixed(0)} ${service.currency}',
                                style: const TextStyle(color: Color(AppColors.orange), fontWeight: FontWeight.w700),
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

'''
text = re.sub(r'class _RelatedServices extends StatelessWidget \{.*?class _Section extends StatelessWidget \{', replacement + 'class _Section extends StatelessWidget {', text, count=1, flags=re.S)
service_details.write_text(text, encoding='utf-8')

request_screen = root / 'request_service_screen.dart'
text = request_screen.read_text(encoding='utf-8')
replacement = r'''class _ServiceMiniCard extends StatelessWidget {
  const _ServiceMiniCard({required this.service});

  final ServiceModel service;

  @override
  Widget build(BuildContext context) {
    final image = service.primaryImage;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(AppColors.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: image == null
                  ? Container(
                      width: 76,
                      height: 76,
                      color: const Color(AppColors.surface),
                      child: const Icon(Icons.handyman_outlined, color: Color(AppColors.darkBlue)),
                    )
                  : Image.network(
                      image,
                      width: 76,
                      height: 76,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: 76,
                        height: 76,
                        color: const Color(AppColors.surface),
                        child: const Icon(Icons.handyman_outlined),
                      ),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(service.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, color: Color(AppColors.darkBlue))),
                  const SizedBox(height: 6),
                  Text(service.vendorName, style: const TextStyle(fontSize: 12, color: Color(AppColors.textSecondary))),
                  const SizedBox(height: 6),
                  Text('${service.price.toStringAsFixed(0)} ${service.currency} / ${service.priceUnit}', style: const TextStyle(color: Color(AppColors.orange), fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ],
        ),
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
      title: 'مكان تقديم الخدمة',
      icon: Icons.location_on_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('مناطق التغطية المتاحة لدى التاجر:', style: TextStyle(fontSize: 12, color: Color(AppColors.textSecondary))),
          const SizedBox(height: 9),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: service.coverageAreas.map((area) => Chip(label: Text(area), backgroundColor: const Color(AppColors.surface))).toList(),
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
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(AppColors.border))),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [Icon(icon, color: const Color(AppColors.darkBlue)), const SizedBox(width: 8), Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: Color(AppColors.darkBlue)))]),
            const SizedBox(height: 12),
            child,
          ],
        ),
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
      decoration: BoxDecoration(color: const Color(AppColors.error).withOpacity(.08), borderRadius: BorderRadius.circular(10)),
      child: Text(message, style: const TextStyle(color: Color(AppColors.error))),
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
            const Icon(Icons.cloud_off, size: 54, color: Color(AppColors.textSecondary)),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('إعادة المحاولة')),
          ],
        ),
      ),
    );
  }
}

String _formatDate(DateTime date) => '${date.day.toString().padLeft(2, "0")}/${date.month.toString().padLeft(2, "0")}/${date.year}';
'''
text = re.sub(r'class _ServiceMiniCard extends StatelessWidget \{.*?String _formatDate\(DateTime date\) => .*?;\n', replacement, text, count=1, flags=re.S)
request_screen.write_text(text, encoding='utf-8')

tracking_screen = root / 'service_request_tracking_screen.dart'
text = tracking_screen.read_text(encoding='utf-8')
replacement = r'''class _RequestHeader extends StatelessWidget {
  const _RequestHeader({required this.request});

  final ServiceRequestModel request;

  @override
  Widget build(BuildContext context) {
    final badgeColor = request.isCancelled ? const Color(AppColors.error).withOpacity(.9) : Colors.white.withOpacity(.16);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(AppColors.darkBlue), Color(0xFF1976B8)]), borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('رقم طلب الخدمة', style: TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(height: 4),
          Text('#${request.requestNumber}', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: badgeColor, borderRadius: BorderRadius.circular(10)),
            child: Row(children: [Icon(request.isCancelled ? Icons.cancel_outlined : Icons.engineering_outlined, color: const Color(AppColors.orange)), const SizedBox(width: 8), Text(request.statusLabel, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))]),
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
      title: 'مراحل تنفيذ الخدمة',
      icon: Icons.route_outlined,
      child: Column(
        children: steps.asMap().entries.map((entry) {
          final index = entry.key;
          final step = entry.value;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(children: [
                Container(width: 30, height: 30, decoration: BoxDecoration(shape: BoxShape.circle, color: step.completed || step.current ? const Color(AppColors.orange) : const Color(AppColors.border)), child: Icon(step.completed ? Icons.check : Icons.circle, size: step.completed ? 18 : 8, color: step.completed || step.current ? Colors.white : const Color(AppColors.textSecondary))),
                if (index < steps.length - 1) Container(width: 2, height: 32, color: step.completed ? const Color(AppColors.orange) : const Color(AppColors.border)),
              ]),
              const SizedBox(width: 12),
              Padding(padding: const EdgeInsets.only(top: 5), child: Text(step.label, style: TextStyle(fontWeight: step.current ? FontWeight.w700 : FontWeight.w500, color: step.current ? const Color(AppColors.darkBlue) : const Color(AppColors.textSecondary)))),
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
      title: 'بيانات الخدمة',
      icon: Icons.handyman_outlined,
      child: Column(
        children: [
          Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: image == null ? Container(width: 76, height: 76, color: const Color(AppColors.surface), child: const Icon(Icons.handyman_outlined, color: Color(AppColors.darkBlue))) : Image.network(image, width: 76, height: 76, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(width: 76, height: 76, color: const Color(AppColors.surface), child: const Icon(Icons.handyman_outlined))),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(service.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, color: Color(AppColors.darkBlue))), const SizedBox(height: 5), Text(request.vendorName, style: const TextStyle(fontSize: 12, color: Color(AppColors.textSecondary))), const SizedBox(height: 5), Text('${service.price.toStringAsFixed(0)} ${service.currency}', style: const TextStyle(fontWeight: FontWeight.w700, color: Color(AppColors.orange)))])),
          ]),
          const Divider(height: 22),
          Row(children: [Expanded(child: _Metric(icon: Icons.schedule, label: 'المدة', value: _duration(request.estimatedDurationMinutes))), Expanded(child: _Metric(icon: Icons.star, label: 'التقييم', value: service.rating.toStringAsFixed(1)))]),
        ],
      ),
    );
  }
}

class _DescriptionCard extends StatelessWidget {
  const _DescriptionCard({required this.details});

  final String details;

  @override
  Widget build(BuildContext context) => _SectionCard(title: 'وصف الطلب', icon: Icons.notes_outlined, child: Text(details, style: const TextStyle(height: 1.6, color: Color(AppColors.textPrimary))));
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({required this.request});

  final ServiceRequestModel request;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: 'موعد التنفيذ',
      icon: Icons.calendar_month_outlined,
      child: Row(children: [Expanded(child: _Metric(icon: Icons.event_outlined, label: 'التاريخ', value: request.scheduledDate == null ? 'سيحدد لاحقًا' : _formatDate(request.scheduledDate!))), Expanded(child: _Metric(icon: Icons.access_time_outlined, label: 'الوقت', value: request.scheduledTime ?? 'سيحدد لاحقًا')), if (request.estimatedArrivalMinutes != null) Expanded(child: _Metric(icon: Icons.timer_outlined, label: 'الوصول المتوقع', value: '${request.estimatedArrivalMinutes} دقيقة'))]),
    );
  }
}

class _TechnicianCard extends StatelessWidget {
  const _TechnicianCard({required this.request});

  final ServiceRequestModel request;

  @override
  Widget build(BuildContext context) => _SectionCard(title: 'الفني المكلف', icon: Icons.engineering_outlined, child: Row(children: [const CircleAvatar(backgroundColor: Color(AppColors.surface), child: Icon(Icons.person_outline, color: Color(AppColors.darkBlue))), const SizedBox(width: 10), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(request.technicianName, style: const TextStyle(fontWeight: FontWeight.w700)), if (request.technician['phone'] != null) Text(request.technician['phone'].toString(), style: const TextStyle(fontSize: 12, color: Color(AppColors.textSecondary)))]))]));
}

class _VendorCard extends StatelessWidget {
  const _VendorCard({required this.request, required this.onChat});

  final ServiceRequestModel request;
  final VoidCallback onChat;

  @override
  Widget build(BuildContext context) => _SectionCard(title: 'بيانات التاجر', icon: Icons.storefront_outlined, child: Row(children: [const CircleAvatar(backgroundColor: Color(AppColors.surface), child: Icon(Icons.storefront_outlined, color: Color(AppColors.darkBlue))), const SizedBox(width: 10), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(request.vendorName, style: const TextStyle(fontWeight: FontWeight.w700)), const Text('تاجر خدمات معتمد', style: TextStyle(fontSize: 11, color: Color(AppColors.textSecondary)))])), IconButton(onPressed: onChat, icon: const Icon(Icons.chat_bubble_outline, color: Color(AppColors.darkBlue)))]));
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, size: 18, color: const Color(AppColors.orange)), const SizedBox(width: 6), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(fontSize: 10, color: Color(AppColors.textSecondary))), const SizedBox(height: 2), Text(value, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12))]))]);
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.icon, required this.child});

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(AppColors.border))), child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Icon(icon, color: const Color(AppColors.darkBlue)), const SizedBox(width: 8), Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: Color(AppColors.darkBlue)))]), const SizedBox(height: 12), child]));
}

class _ConfirmedBanner extends StatelessWidget {
  const _ConfirmedBanner();

  @override
  Widget build(BuildContext context) => Container(margin: const EdgeInsets.only(top: 14), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(AppColors.success).withOpacity(.1), borderRadius: BorderRadius.circular(12)), child: const Row(children: [Icon(Icons.check_circle, color: Color(AppColors.success)), SizedBox(width: 8), Expanded(child: Text('تم تأكيد استلام الخدمة. شكرًا لاستخدام AurexSafe.', style: TextStyle(color: Color(AppColors.success), fontWeight: FontWeight.w700)))]));
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.cloud_off, size: 54, color: Color(AppColors.textSecondary)), const SizedBox(height: 12), Text(message, textAlign: TextAlign.center), const SizedBox(height: 16), OutlinedButton(onPressed: onRetry, child: const Text('إعادة المحاولة'))])));
}

String _formatDate(DateTime date) => '${date.day.toString().padLeft(2, "0")}/${date.month.toString().padLeft(2, "0")}/${date.year}';
String _duration(int? minutes) {
  if (minutes == null || minutes <= 0) return 'حسب الخدمة';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return hours == 0 ? '$minutes دقيقة' : rest == 0 ? '$hours ساعة' : '$hours ساعة و$rest د';
}
'''
text = re.sub(r'class _RequestHeader extends StatelessWidget \{.*?String _duration\(int\? minutes\) \{.*?\n\}\n', replacement, text, count=1, flags=re.S)
tracking_screen.write_text(text, encoding='utf-8')
