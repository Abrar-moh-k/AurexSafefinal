import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/complaint_model.dart';
import '../services/complaint_service.dart';

enum ComplaintDetailsStatus { initial, loading, loaded, error }

class ComplaintDetailsController extends ChangeNotifier {
  ComplaintDetailsController({required this.complaintId, ComplaintService? service})
      : _service = service ?? ComplaintService();

  final int complaintId;
  final ComplaintService _service;

  ComplaintDetailsStatus status = ComplaintDetailsStatus.initial;
  ComplaintModel? complaint;
  String? errorMessage;

  bool get isLoading => status == ComplaintDetailsStatus.loading;

  Future<void> load() async {
    status = ComplaintDetailsStatus.loading;
    errorMessage = null;
    notifyListeners();
    try {
      complaint = await _service.fetch(complaintId);
      status = ComplaintDetailsStatus.loaded;
    } on ApiException catch (error) {
      status = ComplaintDetailsStatus.error;
      errorMessage = error.isUnauthorized ? 'انتهت الجلسة. سجّل الدخول من جديد.' : error.message;
    } catch (_) {
      status = ComplaintDetailsStatus.error;
      errorMessage = 'تعذر تحميل تفاصيل الشكوى.';
    }
    notifyListeners();
  }
}
