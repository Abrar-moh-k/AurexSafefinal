import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../controllers/complaint_controller.dart';
import '../models/complaint_model.dart';

/// Complaint submission + history.
///
/// Layout rules applied here:
///  * a single scroll view so nothing is pushed off-screen on small devices,
///  * `LayoutBuilder` caps the form width on tablets / landscape,
///  * every rejection (client or server) is shown next to the field,
///  * the success card only appears after the server returns a ticket number.
class ComplaintScreen extends StatefulWidget {
  const ComplaintScreen({super.key, this.orderId, this.serviceRequestId, this.vendorId, this.controller});

  final int? orderId;
  final int? serviceRequestId;
  final int? vendorId;
  final ComplaintController? controller;

  @override
  State<ComplaintScreen> createState() => _ComplaintScreenState();
}

class _ComplaintScreenState extends State<ComplaintScreen> {
  late final ComplaintController _controller;
  late final bool _ownsController;
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ??
        ComplaintController(
          orderId: widget.orderId,
          serviceRequestId: widget.serviceRequestId,
          vendorId: widget.vendorId,
        );
    _ownsController = widget.controller == null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.loadMine());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: Text(AppLocalizations.translate('الشكاوى والدعم')),
            actions: [
              IconButton(
                tooltip: AppLocalizations.translate('تحديث'),
                onPressed: _controller.isLoading ? null : _controller.loadMine,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final horizontal = constraints.maxWidth < 600 ? 16.0 : 28.0;
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: ListView(
                      controller: _scrollController,
                      padding: EdgeInsets.fromLTRB(horizontal, 16, horizontal, 32),
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      children: [
                        const _InfoBanner(),
                        if (widget.orderId != null || widget.serviceRequestId != null) ...[
                          const SizedBox(height: 12),
                          _ReferenceCard(orderId: widget.orderId, serviceRequestId: widget.serviceRequestId),
                        ],
                        const SizedBox(height: 16),
                        _FormCard(controller: _controller),
                        const SizedBox(height: 14),
                        _SubmitButton(controller: _controller, onSubmit: _submit),
                        if (_controller.submittedComplaint != null) ...[
                          const SizedBox(height: 14),
                          _SubmittedCard(
                            complaint: _controller.submittedComplaint!,
                            onOpen: () => _openComplaint(_controller.submittedComplaint!.id),
                          ),
                        ],
                        const SizedBox(height: 26),
                        _HistorySection(controller: _controller, onOpen: _openComplaint),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final created = await _controller.submit();
    if (!mounted) return;

    if (created == null) {
      if (_controller.errorMessage != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(_controller.errorMessage!, style: const TextStyle(fontFamily: 'Cairo')),
              backgroundColor: context.appDanger,
            ),
          );
      }
      // Bring the form back into view so the inline errors are visible.
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '${AppLocalizations.translate('تم إرسال الشكوى بنجاح. رقم التذكرة')}: ${created.ticketNumber}',
            style: const TextStyle(fontFamily: 'Cairo'),
          ),
        ),
      );
  }

  void _openComplaint(int id) {
    Navigator.of(context).pushNamed(AppRoutes.complaintDetails, arguments: id);
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.appBrandTint,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.appPrimary.withOpacity(0.25)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline_rounded, color: context.appPrimary, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                AppLocalizations.translate(
                  'يمكنك تقديم شكوى مرتبطة بمنتج أو خدمة أو تاجر أو مندوب، وستتم مراجعتها من إدارة AurexSafe. ستحصل على رقم تذكرة للمتابعة.',
                ),
                style: TextStyle(fontFamily: 'Cairo', fontSize: 12.5, height: 1.6, color: context.appTextPrimary),
              ),
            ),
          ],
        ),
      );
}

class _ReferenceCard extends StatelessWidget {
  const _ReferenceCard({this.orderId, this.serviceRequestId});
  final int? orderId;
  final int? serviceRequestId;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          leading: CircleAvatar(
            backgroundColor: context.appBrandTint,
            child: Icon(Icons.receipt_long_outlined, color: context.appPrimary, size: 20),
          ),
          title: Text(
            AppLocalizations.translate('المرجع المرتبط'),
            style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700, fontSize: 13.5, color: context.appTextPrimary),
          ),
          subtitle: Text(
            orderId != null ? '#ORD-$orderId' : '#SRV-$serviceRequestId',
            style: TextStyle(fontFamily: 'Cairo', color: context.appTextSecondary, fontSize: 12),
          ),
          trailing: Icon(Icons.link_rounded, color: context.appPrimary, size: 18),
        ),
      );
}

class _FormCard extends StatelessWidget {
  const _FormCard({required this.controller});
  final ComplaintController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final errors = controller.fieldErrors;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.translate('تفاصيل الشكوى'),
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            _FieldLabel(text: AppLocalizations.translate('نوع الشكوى'), isRequired: true),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              value: controller.complaintType,
              isExpanded: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.category_outlined, size: 20),
                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              ),
              items: [
                for (final type in ComplaintController.complaintTypes)
                  DropdownMenuItem(
                    value: type.key,
                    child: Text(
                      AppLocalizations.translate(type.value),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontFamily: 'Cairo', fontSize: 13.5),
                    ),
                  ),
              ],
              onChanged: (value) {
                if (value != null) controller.setType(value);
              },
            ),
            const SizedBox(height: 16),
            _FieldLabel(text: AppLocalizations.translate('عنوان الشكوى'), isRequired: true),
            const SizedBox(height: 6),
            TextField(
              controller: controller.titleController,
              onChanged: (_) => controller.refreshForm(),
              textInputAction: TextInputAction.next,
              maxLength: 180,
              decoration: InputDecoration(
                hintText: AppLocalizations.translate('مثال: المنتج وصل تالفًا'),
                errorText: errors['title'],
                counterText: '',
                prefixIcon: const Icon(Icons.text_fields, size: 20),
              ),
            ),
            const SizedBox(height: 12),
            _FieldLabel(text: AppLocalizations.translate('وصف المشكلة'), isRequired: true),
            const SizedBox(height: 6),
            TextField(
              controller: controller.descriptionController,
              onChanged: (_) => controller.refreshForm(),
              minLines: 5,
              maxLines: 8,
              maxLength: 5000,
              keyboardType: TextInputType.multiline,
              decoration: InputDecoration(
                hintText: AppLocalizations.translate(
                  'اكتب ما حدث بالتفصيل: التاريخ، رقم الطلب إن وجد، وما تتوقع من الدعم.',
                ),
                alignLabelWithHint: true,
                errorText: errors['description'],
              ),
            ),
            const SizedBox(height: 8),
            _FieldLabel(text: AppLocalizations.translate('وسيلة التواصل المفضلة')),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final channel in ComplaintController.contactChannels)
                  ChoiceChip(
                    label: Text(
                      AppLocalizations.translate(channel.value),
                      style: const TextStyle(fontFamily: 'Cairo', fontSize: 12.5),
                    ),
                    selected: controller.preferredContact == channel.key,
                    onSelected: (_) => controller.setPreferredContact(channel.key),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: controller.isSubmitting ? null : controller.pickAttachment,
              icon: const Icon(Icons.attach_file_rounded, size: 18),
              label: Text(
                controller.pickedFile == null
                    ? AppLocalizations.translate('إرفاق صورة أو ملف PDF')
                    : controller.pickedFile!.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
            if (errors['attachment'] != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  errors['attachment']!,
                  style: TextStyle(fontFamily: 'Cairo', fontSize: 12, color: context.appDanger),
                ),
              ),
            if (controller.pickedFile != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: controller.clearAttachment,
                  icon: const Icon(Icons.close_rounded, size: 16),
                  label: Text(AppLocalizations.translate('إزالة المرفق'),
                      style: const TextStyle(fontFamily: 'Cairo', fontSize: 12)),
                ),
              ),
            const SizedBox(height: 8),
            CheckboxListTile(
              value: controller.consent,
              onChanged: controller.isSubmitting ? null : (value) => controller.setConsent(value ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(
                AppLocalizations.translate(
                  'أوافق على مشاركة البيانات اللازمة (الطلب/الخدمة والوصف والمرفقات) مع فريق الدعم والتاجر المعني لمعالجة الشكوى.',
                ),
                style: TextStyle(fontFamily: 'Cairo', fontSize: 12, height: 1.6, color: context.appTextPrimary),
              ),
            ),
            if (errors['consent'] != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  errors['consent']!,
                  style: TextStyle(fontFamily: 'Cairo', fontSize: 12, color: context.appDanger),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SubmitButton extends StatelessWidget {
  const _SubmitButton({required this.controller, required this.onSubmit});
  final ComplaintController controller;
  final Future<void> Function() onSubmit;

  @override
  Widget build(BuildContext context) {
    final enabled = !controller.isSubmitting;
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: enabled ? onSubmit : null,
        icon: controller.isSubmitting
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : const Icon(Icons.send_outlined, size: 18),
        label: Text(
          AppLocalizations.translate(controller.isSubmitting ? 'جارٍ إرسال الشكوى...' : 'إرسال الشكوى'),
          style: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
    );
  }
}

class _SubmittedCard extends StatelessWidget {
  const _SubmittedCard({required this.complaint, required this.onOpen});
  final ComplaintModel complaint;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.appSuccess.withOpacity(context.isDarkMode ? 0.16 : 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.appSuccess.withOpacity(0.4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.check_circle_rounded, color: context.appSuccess),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    AppLocalizations.translate('تم استلام شكواك بنجاح'),
                    style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w800, color: context.appSuccess),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${AppLocalizations.translate('رقم التذكرة')}: ${complaint.ticketNumber}',
              style: TextStyle(fontFamily: 'Cairo', fontSize: 13, color: context.appTextPrimary),
            ),
            Text(
              '${AppLocalizations.translate('الحالة')}: ${complaint.statusLabel}',
              style: TextStyle(fontFamily: 'Cairo', fontSize: 12.5, color: context.appTextSecondary),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: onOpen,
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: Text(AppLocalizations.translate('عرض تفاصيل الشكوى')),
              ),
            ),
          ],
        ),
      );
}

class _HistorySection extends StatelessWidget {
  const _HistorySection({required this.controller, required this.onOpen});
  final ComplaintController controller;
  final void Function(int id) onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                AppLocalizations.translate('شكاواي'),
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            if (controller.complaints.isNotEmpty)
              Text(
                '${controller.complaints.length}',
                style: TextStyle(fontFamily: 'Cairo', fontSize: 12.5, color: context.appTextSecondary),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (controller.isLoading && controller.complaints.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (controller.hasError && controller.complaints.isEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.appSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.appBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    controller.errorMessage ?? AppLocalizations.translate('تعذر تحميل الشكاوى.'),
                    style: TextStyle(fontFamily: 'Cairo', fontSize: 12.5, color: context.appTextSecondary),
                  ),
                ),
                TextButton(
                  onPressed: controller.loadMine,
                  child: Text(AppLocalizations.translate('إعادة المحاولة')),
                ),
              ],
            ),
          )
        else if (controller.complaints.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
            decoration: BoxDecoration(
              color: context.appSurfaceMuted,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Icon(Icons.inbox_outlined, size: 30, color: context.appTextSecondary),
                const SizedBox(height: 8),
                Text(
                  AppLocalizations.translate('لا توجد شكاوى سابقة.'),
                  style: TextStyle(fontFamily: 'Cairo', fontSize: 12.5, color: context.appTextSecondary),
                ),
              ],
            ),
          )
        else
          for (final complaint in controller.complaints)
            _ComplaintListCard(complaint: complaint, onTap: () => onOpen(complaint.id)),
      ],
    );
  }
}

class _ComplaintListCard extends StatelessWidget {
  const _ComplaintListCard({required this.complaint, required this.onTap});
  final ComplaintModel complaint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = complaint.isClosed ? context.appSuccess : context.appPrimary;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: color.withOpacity(0.14),
          child: Icon(
            complaint.status == 'resolved' ? Icons.check_circle_outline : Icons.report_problem_outlined,
            color: color,
            size: 20,
          ),
        ),
        title: Text(
          complaint.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700, fontSize: 13.5, color: context.appTextPrimary),
        ),
        subtitle: Text(
          '#${complaint.ticketNumber} · ${complaint.statusLabel}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5, color: context.appTextSecondary),
        ),
        trailing: Icon(
          Directionality.of(context) == TextDirection.rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
          color: context.appTextSecondary,
          size: 20,
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.text, this.isRequired = false});
  final String text;
  final bool isRequired;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Flexible(
            child: Text(
              AppLocalizations.translate(text),
              style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700, fontSize: 13, color: context.appTextPrimary),
            ),
          ),
          if (isRequired)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 4),
              child: Text('*', style: TextStyle(color: context.appDanger, fontWeight: FontWeight.w800)),
            ),
        ],
      );
}
