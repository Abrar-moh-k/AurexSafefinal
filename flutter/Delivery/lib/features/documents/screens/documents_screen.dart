import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../models/delivery_ops_models.dart';
import '../../../services/delivery_service.dart';

/// Document centre: the driver uploads/replaces the legal documents and sees
/// the real review decision from the admin (approved / rejected + reason).
class DeliveryDocumentsScreen extends StatefulWidget {
  const DeliveryDocumentsScreen({super.key, required this.service});

  final DeliveryService service;

  @override
  State<DeliveryDocumentsScreen> createState() =>
      _DeliveryDocumentsScreenState();
}

class _DeliveryDocumentsScreenState extends State<DeliveryDocumentsScreen> {
  static const Map<String, String> _requiredTypes = <String, String>{
    'national_id': 'الهوية الوطنية',
    'driver_license': 'رخصة القيادة',
    'vehicle_registration': 'ملكية المركبة',
    'vehicle_insurance': 'تأمين المركبة',
  };

  List<DeliveryDocumentModel> _documents = <DeliveryDocumentModel>[];
  bool _loading = true;
  String? _error;
  bool _uploading = false;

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
      final docs = await widget.service.documents();
      if (!mounted) return;
      setState(() => _documents = docs);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  DeliveryDocumentModel? _documentFor(String type) {
    for (final doc in _documents) {
      if (doc.documentType == type) return doc;
    }
    return null;
  }

  Future<void> _pickAndUpload(String documentType) async {
    final existing = _documentFor(documentType);
    final expiresController = TextEditingController();
    final numberController =
        TextEditingController(text: existing?.documentNumber ?? '');

    final proceed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            left: AppTheme.s20,
            right: AppTheme.s20,
            top: AppTheme.s20,
            bottom: MediaQuery.viewInsetsOf(context).bottom + AppTheme.s20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${existing == null ? 'رفع' : 'استبدال'} ${_requiredTypes[documentType]}',
                style: AppTheme.sectionTitle
                    .copyWith(color: AppPalette.textPrimary(context)),
              ),
              const SizedBox(height: AppTheme.s16),
              LabeledField(
                label: 'رقم الوثيقة',
                child: TextField(
                  controller: numberController,
                  textInputAction: TextInputAction.next,
                  decoration:
                      const InputDecoration(hintText: 'مثال: 0123456789'),
                ),
              ),
              const SizedBox(height: AppTheme.s12),
              LabeledField(
                label: 'تاريخ الانتهاء',
                helper: 'صيغة YYYY-MM-DD',
                child: TextField(
                  controller: expiresController,
                  keyboardType: TextInputType.datetime,
                  decoration: const InputDecoration(hintText: '2027-12-31'),
                ),
              ),
              const SizedBox(height: AppTheme.s20),
              FilledButton.icon(
                onPressed: () => Navigator.pop(context, true),
                icon: const Icon(Icons.upload_file_rounded, size: 18),
                label: const Text('اختيار الملف ورفعه'),
              ),
            ],
          ),
        );
      },
    );

    if (proceed != true) return;

    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'pdf', 'webp'],
      withData: false,
    );

    final path = picked?.files.single.path;
    if (path == null) {
      if (mounted && picked != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر قراءة الملف المحدد.')),
        );
      }
      return;
    }

    setState(() => _uploading = true);
    try {
      await widget.service.uploadDocument(
        documentType: documentType,
        filePath: path,
        documentNumber: numberController.text.trim(),
        expiresAt: expiresController.text.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('تم رفع الوثيقة، وهي الآن قيد مراجعة الإدارة.')),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _uploading = false);
      numberController.dispose();
      expiresController.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'مركز الوثائق',
      refresh: _load,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            color: AppPalette.surfaceAlt(context),
            borderColor: AppPalette.surfaceAlt(context),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded,
                    size: 20, color: AppPalette.primary(context)),
                const SizedBox(width: AppTheme.s8),
                Expanded(
                  child: Text(
                    'يجب اعتماد الوثائق الأربع قبل تفعيل المناوبة. الوثائق المنتهية توقف استقبال المهام تلقائيًا.',
                    style: AppTheme.secondary
                        .copyWith(color: AppPalette.textMuted(context)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTheme.s16),
          if (_loading)
            const Padding(
                padding: EdgeInsets.only(top: 48),
                child: Center(child: CircularProgressIndicator()))
          else if (_error != null)
            AppErrorState(message: _error!, onRetry: _load)
          else
            ..._requiredTypes.entries.map((entry) => Padding(
                  padding: const EdgeInsets.only(bottom: AppTheme.s12),
                  child: _documentCard(entry.key, entry.value),
                )),
          if (_uploading)
            const Padding(
              padding: EdgeInsets.only(top: AppTheme.s8),
              child: LinearProgressIndicator(minHeight: 3),
            ),
        ],
      ),
    );
  }

  Widget _documentCard(String type, String label) {
    final doc = _documentFor(type);
    final statusKey = doc == null
        ? 'missing'
        : (doc.isExpired ? 'expired' : doc.reviewStatus);
    final statusLabel = doc == null
        ? 'لم تُرفع'
        : doc.isExpired
            ? 'منتهية'
            : doc.reviewStatusLabel;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                    color: AppPalette.surfaceAlt(context),
                    shape: BoxShape.circle),
                child: Icon(
                  doc == null
                      ? Icons.upload_file_outlined
                      : (doc.isApproved
                          ? Icons.verified_rounded
                          : Icons.description_outlined),
                  size: 20,
                  color: doc != null && doc.isApproved
                      ? const Color(0xFF0F8A5F)
                      : AppPalette.primary(context),
                ),
              ),
              const SizedBox(width: AppTheme.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: AppTheme.cardTitle
                            .copyWith(color: AppPalette.textPrimary(context))),
                    if (doc?.documentNumber?.isNotEmpty == true)
                      Text(doc!.documentNumber!,
                          style: AppTheme.caption
                              .copyWith(color: AppPalette.textMuted(context))),
                    if (doc?.expiresAt != null)
                      Text(
                        'تنتهي في ${doc!.expiresAt!.year}/${doc.expiresAt!.month}/${doc.expiresAt!.day}',
                        style: AppTheme.caption.copyWith(
                          color: doc.expiresSoon
                              ? AppTheme.warning
                              : AppPalette.textMuted(context),
                        ),
                      ),
                  ],
                ),
              ),
              StatusPill(label: statusLabel, status: statusKey),
            ],
          ),
          if (doc?.rejectionReason != null &&
              doc!.rejectionReason!.isNotEmpty) ...[
            const SizedBox(height: AppTheme.s8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppTheme.s12),
              decoration: BoxDecoration(
                color: AppTheme.dangerTint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'سبب الرفض: ${doc.rejectionReason}',
                style: AppTheme.secondary.copyWith(color: AppTheme.danger),
              ),
            ),
          ],
          const SizedBox(height: AppTheme.s12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _uploading ? null : () => _pickAndUpload(type),
                  icon: Icon(
                      doc == null
                          ? Icons.add_rounded
                          : Icons.swap_horiz_rounded,
                      size: 18),
                  label: Text(doc == null ? 'رفع الوثيقة' : 'استبدال'),
                ),
              ),
              if (doc != null && !doc.isApproved) ...[
                const SizedBox(width: AppTheme.s8),
                IconButton(
                  tooltip: 'حذف الوثيقة',
                  onPressed: _uploading
                      ? null
                      : () async {
                          try {
                            await widget.service.deleteDocument(doc.id);
                            await _load();
                          } catch (e) {
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(e.toString())));
                          }
                        },
                  icon: const Icon(Icons.delete_outline_rounded,
                      color: AppTheme.danger),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
