import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/admin_finance_models.dart';
import '../services/admin_finance_services.dart';

enum FinanceExtraState { idle, loading, ready, error }

class AdminFinanceExtraController extends ChangeNotifier {
  AdminFinanceExtraController({AdminFinanceExtraService? service}) : _service = service ?? AdminFinanceExtraService();
  final AdminFinanceExtraService _service;
  FinanceExtraState state = FinanceExtraState.idle;
  List<AdminCommissionRuleItem> rules = [];
  List<AdminCommissionEntryItem> entries = [];
  List<AdminWalletItem> wallets = [];
  List<AdminDisputeItem> disputes = [];
  String? errorMessage;
  Future<void> loadRules() async { await _load(() async => rules = await _service.rules()); }
  Future<void> loadEntries() async { await _load(() async => entries = await _service.entries()); }
  Future<void> loadWallets() async { await _load(() async => wallets = await _service.wallets()); }
  Future<void> loadDisputes({String? status}) async { await _load(() async => disputes = await _service.disputes(status: status)); }
  Future<void> createRule({required String name, required double productRate, required double serviceRate}) async { await _service.createRule(name: name, productRate: productRate, serviceRate: serviceRate); await loadRules(); }
  Future<void> updateDispute(int id, String status) async { await _service.updateDisputeStatus(id, status); await loadDisputes(); }
  Future<void> _load(Future<void> Function() action) async { state = FinanceExtraState.loading; errorMessage = null; notifyListeners(); try { await action(); state = FinanceExtraState.ready; } on ApiException catch (error) { errorMessage = error.message; state = FinanceExtraState.error; } catch (_) { errorMessage = 'تعذر تحميل بيانات الوحدة المالية.'; state = FinanceExtraState.error; } notifyListeners(); }
}
