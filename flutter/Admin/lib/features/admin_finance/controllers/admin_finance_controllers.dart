import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/admin_finance_models.dart';
import '../services/admin_finance_services.dart';

enum AdminFinanceState { idle, loading, ready, error }

class AdminPaymentsController extends ChangeNotifier {
  AdminPaymentsController({AdminPaymentsService? service}) : _service = service ?? AdminPaymentsService();
  final AdminPaymentsService _service;
  AdminFinanceState state = AdminFinanceState.idle;
  AdminPaymentsPage? pageData;
  AdminPaymentItem? selected;
  String search = '';
  String? status;
  String? errorMessage;
  int currentPage = 1;
  Future<void> load({int page = 1}) async { currentPage = page; state = AdminFinanceState.loading; errorMessage = null; notifyListeners(); try { pageData = await _service.fetch(search: search, status: status, page: page); state = AdminFinanceState.ready; } on ApiException catch (error) { errorMessage = error.message; state = AdminFinanceState.error; } catch (_) { errorMessage = 'تعذر تحميل المدفوعات.'; state = AdminFinanceState.error; } notifyListeners(); }
  Future<void> open(int id) async { try { selected = await _service.show(id); notifyListeners(); } on ApiException catch (error) { errorMessage = error.message; notifyListeners(); } }
  Future<bool> verifySelected({String? note}) async { final item = selected; if (item == null) return false; try { selected = await _service.verify(item.id, note: note); await load(page: currentPage); return true; } on ApiException catch (error) { errorMessage = error.message; notifyListeners(); return false; } }
  Future<bool> rejectSelected({required String note}) async { final item = selected; if (item == null) return false; try { selected = await _service.reject(item.id, note: note); await load(page: currentPage); return true; } on ApiException catch (error) { errorMessage = error.message; notifyListeners(); return false; } }
}
