import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_async_state.dart';
import '../controllers/complaint_details_controller.dart';
import '../models/complaint_model.dart';

/// Full complaint view: status, timeline, resolution and attachment.
class ComplaintDetailsScreen extends StatefulWidget {
  const ComplaintDetailsScreen({super.key, required this.complaintId, this.controller});

  final int complaintId;
  final ComplaintDetailsController? controller;

  @override
  State<ComplaintDetailsScreen> createState() => _ComplaintDetailsScreenState();
}

class _ComplaintDetailsScreenState extends State<ComplaintDetailsScreen> {
  late final ComplaintDetailsController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? ComplaintDetailsController(complaintId: widget.complaintId);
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
    final theme = Theme.of(context);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final complaint = _controller.complaint;
        return Scaffold(
          appBar: AppBar(
            title: Text(
              complaint == null
                  ? AppLocalizations.translate('تفاصيل الشكوى')
                  : '#${complaint.ticketNumber}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              IconButton(
                tooltip: AppLocalizations.translate('تحديث'),
                onPressed: _controller.isLoading ? null : _controller.load,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          body: SafeArea(
            child: Builder(
              builder: (context) {
                if (_controller.isLoading && complaint == null) {
                  return AppLoadingState(message: AppLocalizations.translate('جارٍ تحميل الشكوى...'));
                }
                if (complaint == null) {
                  return AppErrorState(
                    message: _controller.errorMessage ?? AppLocalizations.translate('تعذر تحميل الشكوى.'),
                    onRetry: _controller.load,
                  );
                }
                return RefreshIndicator(
                  color: theme.colorScheme.primary,
                  onRefresh: _controller.load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                    children: [
                      _StatusHeader(complaint: complaint),
                      const SizedBox(height: 16),
                      _DetailsCard(complaint: complaint),
                      if ((complaint.resolution ?? '').trim().isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _ResolutionCard(complaint: complaint),
                      ],
                      const SizedBox(height: 16),
                      _Timeline(complaint: complaint),
                      const SizedBox(height: 20),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => Navigator.of(context).pushNamed(
                              AppRoutes.complaint,
                              arguments: {
                                if (complaint.orderId != null) 'orderId': complaint.orderId,
                                if (complaint.serviceRequestId != null)
                                  'serviceRequestId': complaint.serviceRequestId,
                              },
                            ),
                            icon: const Icon(Icons.add_comment_outlined, size: 18),
                            label: Text(AppLocalizations.translate('شكوى جديدة')),
                          ),
                          FilledButton.icon(
                            onPressed: () => Navigator.of(context).pushNamed(AppRoutes.chatbot),
                            icon: const Icon(Icons.support_agent_rounded, size: 18),
                            label: Text(AppLocalizations.translate('تواصل مع الدعم')),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _StatusHeader extends StatelessWidget {
  const _StatusHeader({required this.complaint});
  final ComplaintModel complaint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _statusColor(context, complaint.status);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(context.isDarkMode ? 0.16 : 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  complaint.title,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  complaint.statusLabel,
                  style: TextStyle(color: color, fontFamily: 'Cairo', fontWeight: FontWeight.w800, fontSize: 11.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _MetaChip(icon: Icons.confirmation_number_outlined, label: '#${complaint.ticketNumber}'),
              _MetaChip(icon: Icons.category_outlined, label: complaint.typeLabel ?? complaint.complaintType),
              if (_formatDate(complaint.createdAt).isNotEmpty)
                _MetaChip(icon: Icons.schedule_rounded, label: _formatDate(complaint.createdAt)),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: context.appTextSecondary),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5, color: context.appTextSecondary),
            ),
          ),
        ],
      );
}

class _DetailsCard extends StatelessWidget {
  const _DetailsCard({required this.complaint});
  final ComplaintModel complaint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppLocalizations.translate('وصف المشكلة'),
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(complaint.description, style: theme.textTheme.bodyMedium?.copyWith(height: 1.7)),
            if (complaint.relatedReference.isNotEmpty) ...[
              const SizedBox(height: 14),
              _InfoRow(
                icon: Icons.receipt_long_outlined,
                label: AppLocalizations.translate('المرجع المرتبط'),
                value: complaint.relatedReference,
              ),
            ],
            if ((complaint.preferredContact ?? '').isNotEmpty) ...[
              const SizedBox(height: 10),
              _InfoRow(
                icon: Icons.contact_support_outlined,
                label: AppLocalizations.translate('وسيلة التواصل المفضلة'),
                value: _contactLabel(complaint.preferredContact!),
              ),
            ],
            if (complaint.hasAttachment) ...[
              const SizedBox(height: 10),
              _InfoRow(
                icon: Icons.attach_file_rounded,
                label: AppLocalizations.translate('المرفق'),
                value: complaint.attachmentName ?? AppLocalizations.translate('مرفق'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: context.appTextSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: TextStyle(fontFamily: 'Cairo', fontSize: 12.5, color: context.appTextSecondary),
                children: [
                  TextSpan(text: '$label: '),
                  TextSpan(
                    text: value,
                    style: TextStyle(fontWeight: FontWeight.w700, color: context.appTextPrimary),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
}

class _ResolutionCard extends StatelessWidget {
  const _ResolutionCard({required this.complaint});
  final ComplaintModel complaint;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(context, complaint.status);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(context.isDarkMode ? 0.14 : 0.07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.verified_outlined, size: 18, color: color),
              const SizedBox(width: 8),
              Text(
                AppLocalizations.translate('نتيجة الشكوى'),
                style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w800, color: color),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(complaint.resolution!, style: TextStyle(fontFamily: 'Cairo', height: 1.7, color: context.appTextPrimary)),
        ],
      ),
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.complaint});
  final ComplaintModel complaint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final updates = complaint.updates;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppLocalizations.translate('مسار الشكوى'),
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            if (updates.isEmpty)
              Text(
                AppLocalizations.translate('لا توجد تحديثات بعد.'),
                style: TextStyle(fontFamily: 'Cairo', fontSize: 12.5, color: context.appTextSecondary),
              )
            else
              for (var index = 0; index < updates.length; index++)
                _TimelineTile(
                  update: updates[index],
                  isLast: index == updates.length - 1,
                ),
          ],
        ),
      ),
    );
  }
}

class _TimelineTile extends StatelessWidget {
  const _TimelineTile({required this.update, required this.isLast});
  final ComplaintUpdateModel update;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(context, update.status);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 12,
                height: 12,
                margin: const EdgeInsets.only(top: 4),
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              if (!isLast)
                Expanded(
                  child: Container(width: 2, color: context.appBorder, margin: const EdgeInsets.symmetric(vertical: 2)),
                ),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        update.statusLabel,
                        style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700, fontSize: 13, color: context.appTextPrimary),
                      ),
                      if (update.isAdmin)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            AppLocalizations.translate('فريق الدعم'),
                            style: TextStyle(fontFamily: 'Cairo', fontSize: 9.5, color: color, fontWeight: FontWeight.w700),
                          ),
                        ),
                      if (_formatDateTime(update.createdAt).isNotEmpty)
                        Text(
                          _formatDateTime(update.createdAt),
                          style: TextStyle(fontFamily: 'Cairo', fontSize: 10.5, color: context.appTextSecondary),
                        ),
                    ],
                  ),
                  if ((update.note ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      update.note!,
                      style: TextStyle(fontFamily: 'Cairo', fontSize: 12.5, height: 1.6, color: context.appTextSecondary),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Color _statusColor(BuildContext context, String status) => switch (status) {
      'resolved' => context.appSuccess,
      'rejected' => context.appDanger,
      'under_review' => Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFFFFC46B)
          : const Color(0xFFB26A00),
      _ => context.appPrimary,
    };

String _contactLabel(String value) => switch (value) {
      'phone' => 'اتصال هاتفي',
      'email' => 'بريد إلكتروني',
      'whatsapp' => 'واتساب',
      _ => 'داخل التطبيق',
    };

String _formatDate(DateTime? date) {
  if (date == null) return '';
  final local = date.toLocal();
  return '${local.year}/${local.month.toString().padLeft(2, '0')}/${local.day.toString().padLeft(2, '0')}';
}

String _formatDateTime(DateTime? date) {
  if (date == null) return '';
  final local = date.toLocal();
  return '${_formatDate(local)} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}
