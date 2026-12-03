import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../models/delivery_ops_models.dart';
import '../../../services/delivery_service.dart';

/// Safety centre: SOS-style incident reporting, live location sharing and the
/// history of incidents with their real admin resolution status.
class DeliverySafetyCenterScreen extends StatefulWidget {
  const DeliverySafetyCenterScreen(
      {super.key, required this.service, this.activeDeliveryId});

  final DeliveryService service;
  final int? activeDeliveryId;

  @override
  State<DeliverySafetyCenterScreen> createState() =>
      _DeliverySafetyCenterScreenState();
}

class _DeliverySafetyCenterScreenState
    extends State<DeliverySafetyCenterScreen> {
  static const Map<String, String> _types = <String, String>{
    'accident': 'حادث مروري',
    'harassment': 'تحرش أو تهديد',
    'theft': 'سرقة',
    'unsafe_customer': 'عميل غير آمن',
    'unsafe_location': 'موقع غير آمن',
    'vehicle_breakdown': 'عطل في المركبة',
    'other': 'أخرى',
  };

  List<SafetyIncidentModel> _incidents = <SafetyIncidentModel>[];
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final incidents = await widget.service.incidents();
      if (!mounted) return;
      setState(() => _incidents = incidents);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _report() async {
    final descriptionController = TextEditingController();
    var type = 'unsafe_customer';

    final submit = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: AppTheme.s20,
            right: AppTheme.s20,
            top: AppTheme.s20,
            bottom: MediaQuery.viewInsetsOf(context).bottom + AppTheme.s20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('بلاغ أمان',
                    style: AppTheme.sectionTitle
                        .copyWith(color: AppPalette.textPrimary(context))),
                const SizedBox(height: AppTheme.s8),
                Text(
                  'سنُبلّغ فريق الأمان فورًا مع بيانات البلاغ. إن كنت في خطر مباشر اتصل بالجهات المحلية أولًا.',
                  style: AppTheme.secondary
                      .copyWith(color: AppPalette.textMuted(context)),
                ),
                const SizedBox(height: AppTheme.s16),
                LabeledField(
                  label: 'نوع البلاغ',
                  child: DropdownButtonFormField<String>(
                    value: type,
                    items: _types.entries
                        .map((entry) => DropdownMenuItem(
                            value: entry.key, child: Text(entry.value)))
                        .toList(),
                    onChanged: (value) =>
                        setSheetState(() => type = value ?? type),
                  ),
                ),
                const SizedBox(height: AppTheme.s12),
                LabeledField(
                  label: 'الوصف',
                  child: TextField(
                    controller: descriptionController,
                    maxLines: 4,
                    minLines: 2,
                    decoration: const InputDecoration(
                        hintText:
                            'اشرح الموقف بإيجاز دون مشاركة بيانات حساسة غير لازمة.'),
                  ),
                ),
                const SizedBox(height: AppTheme.s20),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.danger,
                      foregroundColor: Colors.white),
                  onPressed: () => Navigator.pop(context, true),
                  icon:
                      const Icon(Icons.report_gmailerrorred_rounded, size: 18),
                  label: const Text('إرسال البلاغ الآن'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (submit != true) return;

    setState(() => _sending = true);
    try {
      await widget.service.reportIncident(
        incidentType: type,
        description: descriptionController.text,
        deliveryId: widget.activeDeliveryId,
        latitude: LastKnownPosition.latitude,
        longitude: LastKnownPosition.longitude,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('تم إرسال البلاغ. سيتواصل معك فريق الأمان.')),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _sending = false);
      descriptionController.dispose();
    }
  }

  Future<void> _shareLocation() async {
    final lat = LastKnownPosition.latitude;
    final lng = LastKnownPosition.longitude;
    if (lat == null || lng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('لم يُلتقط موقعك بعد. افتح الخريطة لتفعيل تحديد الموقع.')),
      );
      return;
    }
    setState(() => _sending = true);
    try {
      await widget.service.shareLocation(
          latitude: lat,
          longitude: lng,
          accuracy: LastKnownPosition.accuracy,
          deliveryId: widget.activeDeliveryId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('تمت مشاركة موقعك الحالي مع فريق الأمان.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'مركز الأمان',
      refresh: _load,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            color: AppTheme.dangerTint,
            borderColor: AppTheme.danger.withOpacity(0.2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'تنبيه أمان',
                  style: AppTheme.cardTitle.copyWith(
                      color: AppTheme.danger, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'إذا كنت في خطر فوري، اتصل بالطوارئ المحلية أولًا ثم أرسل بلاغًا من هنا ليعرف فريق العمليات موقعك وتفاصيل الموقف.',
                  style: AppTheme.secondary.copyWith(color: AppTheme.danger),
                ),
                const SizedBox(height: AppTheme.s12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.danger,
                            foregroundColor: Colors.white),
                        onPressed: _sending ? null : _report,
                        icon: const Icon(Icons.sos_rounded, size: 18),
                        label: const Text('بلاغ أمان'),
                      ),
                    ),
                    const SizedBox(width: AppTheme.s8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _sending ? null : _shareLocation,
                        icon:
                            const Icon(Icons.share_location_rounded, size: 18),
                        label: const Text('مشاركة موقعي'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTheme.s20),
          const SectionHeader(
              title: 'بلاغاتي',
              subtitle: 'تُراجع كل البلاغات من فريق العمليات'),
          if (_loading)
            const Padding(
                padding: EdgeInsets.only(top: 24),
                child: Center(child: CircularProgressIndicator()))
          else if (_error != null)
            AppErrorState(message: _error!, onRetry: _load)
          else if (_incidents.isEmpty)
            const AppEmptyState(
              icon: Icons.health_and_safety_outlined,
              title: 'لا توجد بلاغات',
              message:
                  'نتمنى أن تبقى دائمًا بأمان. سيظهر هنا أي بلاغ وأي تحديث عليه.',
            )
          else
            ..._incidents.map((incident) => Padding(
                  padding: const EdgeInsets.only(bottom: AppTheme.s8),
                  child: AppCard(
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: const BoxDecoration(
                              color: AppTheme.dangerTint,
                              shape: BoxShape.circle),
                          child: const Icon(Icons.report_rounded,
                              size: 18, color: AppTheme.danger),
                        ),
                        const SizedBox(width: AppTheme.s12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                incident.incidentTypeLabel,
                                style: AppTheme.cardTitle.copyWith(
                                    color: AppPalette.textPrimary(context)),
                              ),
                              if (incident.description?.isNotEmpty == true)
                                Text(
                                  incident.description!,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.caption.copyWith(
                                      color: AppPalette.textMuted(context)),
                                ),
                            ],
                          ),
                        ),
                        StatusPill(
                          label: switch (incident.status) {
                            'resolved' => 'تم الحل',
                            'investigating' => 'قيد التحقيق',
                            'dismissed' => 'مغلق',
                            _ => 'مفتوح',
                          },
                          status: incident.status == 'resolved'
                              ? 'delivered'
                              : incident.status,
                        ),
                      ],
                    ),
                  ),
                )),
        ],
      ),
    );
  }
}

/// In-memory last known position shared between the map screen and the safety
/// centre. Coordinates are only ever sent to our own API, never to a third
/// party, and only when the driver explicitly triggers the action.
class LastKnownPosition {
  const LastKnownPosition._();

  static double? latitude;
  static double? longitude;
  static double? accuracy;

  static void update(double? lat, double? lng, {double? accuracy}) {
    latitude = lat;
    longitude = lng;
    LastKnownPosition.accuracy = accuracy;
  }
}
