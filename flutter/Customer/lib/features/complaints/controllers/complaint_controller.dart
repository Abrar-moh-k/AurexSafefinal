import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../models/complaint_model.dart';
import '../services/complaint_service.dart';

enum ComplaintStatus { initial, loading, submitting, success, error }

/// Drives the complaint form + "my complaints" list.
///
/// The previous version silently did nothing when the button was pressed with
/// invalid input (`submit()` returned `null` without any message), which is
/// exactly the "complaint does not send" symptom. Every rejection now produces
/// a field-level error and the form keeps its content.
class ComplaintController extends ChangeNotifier {
  ComplaintController({
    this.orderId,
    this.serviceRequestId,
    this.vendorId,
    ComplaintService? service,
  }) : _service = service ?? ComplaintService();

  final int? orderId;
  final int? serviceRequestId;
  final int? vendorId;
  final ComplaintService _service;

  static const List<MapEntry<String, String>> complaintTypes = [
    MapEntry('product', 'مشكلة في منتج'),
    MapEntry('service', 'مشكلة في خدمة'),
    MapEntry('delivery', 'تأخر في التوصيل'),
    MapEntry('courier', 'مشكلة مع المندوب'),
    MapEntry('payment', 'مشكلة في الدفع'),
    MapEntry('vendor', 'مشكلة مع التاجر'),
    MapEntry('technical', 'مشكلة تقنية'),
    MapEntry('account', 'مشكلة في الحساب'),
    MapEntry('other', 'شكوى أخرى'),
  ];

  static const List<MapEntry<String, String>> contactChannels = [
    MapEntry('app', 'داخل التطبيق'),
    MapEntry('phone', 'اتصال هاتفي'),
    MapEntry('email', 'بريد إلكتروني'),
    MapEntry('whatsapp', 'واتساب'),
  ];

  ComplaintStatus status = ComplaintStatus.initial;
  List<ComplaintModel> complaints = <ComplaintModel>[];
  ComplaintModel? submittedComplaint;
  PlatformFile? pickedFile;
  String complaintType = 'product';
  String preferredContact = 'app';
  bool consent = false;
  String? errorMessage;
  final Map<String, String> fieldErrors = <String, String>{};

  final titleController = TextEditingController();
  final descriptionController = TextEditingController();

  bool get isSubmitting => status == ComplaintStatus.submitting;
  bool get isLoading => status == ComplaintStatus.loading;
  bool get hasError => status == ComplaintStatus.error;

  bool get canSubmit =>
      titleController.text.trim().length >= 4 &&
      descriptionController.text.trim().length >= 10 &&
      consent &&
      !isSubmitting;

  void setType(String value) {
    if (complaintType == value) return;
    complaintType = value;
    notifyListeners();
  }

  void setPreferredContact(String value) {
    if (preferredContact == value) return;
    preferredContact = value;
    notifyListeners();
  }

  void setConsent(bool value) {
    consent = value;
    if (value) fieldErrors.remove('consent');
    notifyListeners();
  }

  Future<void> pickAttachment() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        withData: false,
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
      );
      if (result != null && result.files.single.path != null) {
        pickedFile = result.files.single;
        fieldErrors.remove('attachment');
        notifyListeners();
      }
    } catch (_) {
      fieldErrors['attachment'] = 'تعذر فتح الملفات. حاول مرة أخرى.';
      notifyListeners();
    }
  }

  void clearAttachment() {
    pickedFile = null;
    notifyListeners();
  }

  /// Called from `onChanged` so the button state and inline errors stay fresh.
  void refreshForm() => notifyListeners();

  Future<void> loadMine() async {
    status = ComplaintStatus.loading;
    errorMessage = null;
    notifyListeners();
    try {
      complaints = await _service.fetchMine();
      status = ComplaintStatus.initial;
    } on ApiException catch (error) {
      status = ComplaintStatus.error;
      errorMessage = _friendly(error);
    } catch (_) {
      status = ComplaintStatus.error;
      errorMessage = 'تعذر تحميل الشكاوى. تحقق من الاتصال وحاول مرة أخرى.';
    }
    notifyListeners();
  }

  /// Validates locally first (so the customer always gets feedback), then
  /// submits. Returns the created complaint or `null` when nothing was sent.
  Future<ComplaintModel?> submit() async {
    if (isSubmitting) return null;

    fieldErrors.clear();
    errorMessage = null;

    final title = titleController.text.trim();
    final description = descriptionController.text.trim();

    if (title.isEmpty) {
      fieldErrors['title'] = 'أدخل عنوانًا موجزًا للشكوى.';
    } else if (title.length < 4) {
      fieldErrors['title'] = 'العنوان قصير جدًا (٤ أحرف على الأقل).';
    }
    if (description.isEmpty) {
      fieldErrors['description'] = 'اكتب وصف المشكلة.';
    } else if (description.length < 10) {
      fieldErrors['description'] = 'أضف تفاصيل أكثر (١٠ أحرف على الأقل).';
    }
    if (!consent) {
      fieldErrors['consent'] = 'يجب الموافقة على مشاركة البيانات اللازمة لمعالجة الشكوى.';
    }

    if (fieldErrors.isNotEmpty) {
      errorMessage = 'راجع الحقول المحددة قبل الإرسال.';
      notifyListeners();
      return null;
    }

    status = ComplaintStatus.submitting;
    notifyListeners();

    try {
      String? attachmentUrl;
      String? attachmentName;
      if (pickedFile?.path != null) {
        final uploaded = await _service.upload(pickedFile!.path!);
        attachmentUrl = uploaded['url']?.toString();
        attachmentName = uploaded['name']?.toString();
        if (attachmentUrl == null) {
          status = ComplaintStatus.initial;
          fieldErrors['attachment'] = 'تعذر رفع المرفق. أعد المحاولة أو أرسل الشكوى بدونه.';
          errorMessage = fieldErrors['attachment'];
          notifyListeners();
          return null;
        }
      }

      final created = await _service.create(
        type: complaintType,
        title: title,
        description: description,
        consent: consent,
        preferredContact: preferredContact,
        orderId: orderId,
        serviceRequestId: serviceRequestId,
        vendorId: vendorId,
        attachmentUrl: attachmentUrl,
        attachmentName: attachmentName,
      );

      submittedComplaint = created;
      complaints = [created, ...complaints.where((item) => item.id != created.id)];
      titleController.clear();
      descriptionController.clear();
      pickedFile = null;
      consent = false;
      status = ComplaintStatus.success;
      notifyListeners();
      return created;
    } on ApiException catch (error) {
      _applyApiErrors(error);
      status = ComplaintStatus.initial;
      errorMessage = error.message;
      notifyListeners();
      return null;
    } catch (_) {
      status = ComplaintStatus.initial;
      errorMessage = 'تعذر إرسال الشكوى. تحقق من الاتصال وحاول مرة أخرى.';
      notifyListeners();
      return null;
    }
  }

  void _applyApiErrors(ApiException error) {
    final errors = error.errors;
    if (errors == null) return;
    errors.forEach((key, value) {
      final message = value is List && value.isNotEmpty
          ? value.first.toString()
          : value?.toString() ?? '';
      if (message.isEmpty) return;
      fieldErrors[key] = message;
    });
  }

  String _friendly(ApiException error) {
    if (error.isUnauthorized) return 'انتهت الجلسة. سجّل الدخول من جديد.';
    return error.message;
  }

  @override
  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
    super.dispose();
  }
}
