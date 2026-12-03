import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../models/finance_approval_models.dart';
import '../services/finance_approval_service.dart';

/// Financial approvals: refund and withdrawal queues with maker/checker rules.
///
/// The screen exposes only the transitions the backend allows:
///   pending_approval -> approve (independent checker) / reject
///   approved_pending_provider -> settle (provider reference, money moves once)
class FinanceApprovalsScreen extends StatelessWidget {
  const FinanceApprovalsScreen({super.key, this.currentUserId});

  final int? currentUserId;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'اعتمادات مالية',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'فصل المهام: مَن ينشئ الطلب لا يعتمده، ومَن يعتمده لا ينفّذ التسوية. القاعدة مفروضة في الباك إند.',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const TabBar(
            tabs: <Widget>[
              Tab(text: 'الاستردادات'),
              Tab(text: 'السحوبات'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: <Widget>[
                _QueuePanel(kind: _QueueKind.refund, currentUserId: currentUserId),
                _QueuePanel(kind: _QueueKind.withdrawal, currentUserId: currentUserId),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum _QueueKind { refund, withdrawal }

class _QueuePanel extends StatefulWidget {
  const _QueuePanel({required this.kind, this.currentUserId});

  final _QueueKind kind;
  final int? currentUserId;

  @override
  State<_QueuePanel> createState() => _QueuePanelState();
}

class _QueuePanelState extends State<_QueuePanel> with AutomaticKeepAliveClientMixin {
  final FinanceApprovalService _service = FinanceApprovalService();

  bool _loading = true;
  bool _busy = false;
  String? _error;
  FinanceApprovalQueue? _queue;
  String? _statusFilter;

  bool get _isRefund => widget.kind == _QueueKind.refund;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final FinanceApprovalQueue queue = await _service.queue(refund: _isRefund, status: _statusFilter);
      if (!mounted) return;
      setState(() {
        _queue = queue;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _friendly(error);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_loading && _queue == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _queue == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.error_outline_rounded, size: 42, color: Color(AppColors.error)),
              const SizedBox(height: 10),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: () => _load(), child: const Text('إعادة المحاولة')),
            ],
          ),
        ),
      );
    }

    final FinanceApprovalQueue queue = _queue!;
    return RefreshIndicator(
      onRefresh: () => _load(silent: true),
      child: Stack(
        children: <Widget>[
          ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              _stats(context, queue),
              const SizedBox(height: 12),
              _filters(context),
              const SizedBox(height: 12),
              if (queue.items.isEmpty)
                Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Theme.of(context).colorScheme.surfaceContainerHighest
                        : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outline.withOpacity(0.6),
                    ),
                  ),
                  child: Column(
                    children: <Widget>[
                      const Icon(Icons.inbox_outlined, size: 38),
                      const SizedBox(height: 8),
                      Text(
                        _isRefund ? 'لا طلبات استرداد في هذه الحالة.' : 'لا طلبات سحب في هذه الحالة.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              else
                for (final FinanceApprovalItem item in queue.items) ...<Widget>[
                  _card(context, item),
                  const SizedBox(height: 10),
                ],
              const SizedBox(height: 6),
              Text(
                'إجمالي ${queue.total} طلب · صفحة ${queue.currentPage} من ${queue.lastPage}',
                style: TextStyle(
                  fontSize: 11.5,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          if (_busy)
            const Positioned.fill(
              child: ColoredBox(
                color: Color(0x22000000),
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
        ],
      ),
    );
  }

  Widget _stats(BuildContext context, FinanceApprovalQueue queue) {
    final List<(String, String, Color)> entries = <(String, String, Color)>[
      ('بانتظار الاعتماد', '${queue.stats['pending'] ?? 0}', const Color(0xFFB7791F)),
      (
        'بانتظار التسوية',
        '${queue.stats['approved_awaiting_settlement'] ?? 0}',
        const Color(AppColors.brandBurgundy),
      ),
      ('منفّذة', '${queue.stats['completed'] ?? 0}', const Color(AppColors.success)),
      ('مرفوضة', '${queue.stats['rejected'] ?? 0}', const Color(AppColors.error)),
    ];
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: <Widget>[
        for (final (String label, String value, Color color) in entries)
          Container(
            width: 170,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Theme.of(context).colorScheme.surfaceContainerHighest
                  : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withOpacity(0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(value, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: color)),
                Text(label, style: const TextStyle(fontSize: 11)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _filters(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        SizedBox(
          width: 210,
          child: DropdownButtonFormField<String?>(
            value: _statusFilter,
            isDense: true,
            decoration: InputDecoration(
              labelText: 'الحالة',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
            items: const <DropdownMenuItem<String?>>[
              DropdownMenuItem<String?>(value: null, child: Text('الكل')),
              DropdownMenuItem<String?>(
                value: 'pending_approval',
                child: Text('بانتظار الاعتماد'),
              ),
              DropdownMenuItem<String?>(
                value: 'approved_pending_provider',
                child: Text('بانتظار التسوية'),
              ),
              DropdownMenuItem<String?>(value: 'completed', child: Text('منفّذ')),
              DropdownMenuItem<String?>(value: 'rejected', child: Text('مرفوض')),
            ],
            onChanged: (String? value) {
              setState(() => _statusFilter = value);
              _load();
            },
          ),
        ),
        OutlinedButton.icon(
          onPressed: () => _load(silent: true),
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('تحديث'),
        ),
      ],
    );
  }

  Widget _card(BuildContext context, FinanceApprovalItem item) {
    final String statusLabel = _statusLabel(item.status);
    final Color statusColor = _statusColor(item.status);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? Theme.of(context).colorScheme.surfaceContainerHighest
            : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).colorScheme.outline.withOpacity(0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                item.reference,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(fontSize: 11, color: statusColor, fontWeight: FontWeight.w700),
                ),
              ),
              const Spacer(),
              Text(
                '${item.amount.toStringAsFixed(2)} SAR',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(item.reason, style: const TextStyle(fontSize: 12.5)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: <Widget>[
              Text('المنشئ: ${item.makerName}', style: const TextStyle(fontSize: 11.5)),
              Text('المراجع: ${item.checkerName}', style: const TextStyle(fontSize: 11.5)),
              if (item.isRefund && item.paymentId != null)
                Text('الدفعة: #${item.paymentId}', style: const TextStyle(fontSize: 11.5)),
              if (!item.isRefund && item.vendorName != null)
                Text('التاجر: ${item.vendorName}', style: const TextStyle(fontSize: 11.5)),
              if (item.providerReference != null && item.providerReference!.isNotEmpty)
                Text('مرجع التحويل: ${item.providerReference}', style: const TextStyle(fontSize: 11.5)),
            ],
          ),
          if (item.isPending || item.isAwaitingSettlement) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                if (item.isPending) ...<Widget>[
                  FilledButton.icon(
                    onPressed: () => _decide(item, approve: true),
                    icon: const Icon(Icons.check_rounded, size: 17),
                    label: const Text('اعتماد'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _decide(item, approve: false),
                    icon: const Icon(Icons.close_rounded, size: 17),
                    label: const Text('رفض'),
                  ),
                ],
                if (item.isAwaitingSettlement)
                  FilledButton.icon(
                    onPressed: () => _settle(item),
                    icon: const Icon(Icons.account_balance_rounded, size: 17),
                    label: const Text('تنفيذ التسوية'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _decide(FinanceApprovalItem item, {required bool approve}) async {
    final TextEditingController note = TextEditingController();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(approve ? 'اعتماد الطلب ${item.reference}' : 'رفض الطلب ${item.reference}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                approve
                    ? 'سيُسجَّل القرار باسمك، ولن تُنقل الأموال إلا في خطوة التسوية المنفصلة.'
                    : 'سيُرفض الطلب ولن تُنقل أي أموال. سبب الرفض إلزامي ويُسجَّل في التدقيق.',
                style: const TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: note,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: approve ? 'ملاحظة المراجعة *' : 'سبب الرفض *',
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              style: approve ? null : FilledButton.styleFrom(backgroundColor: const Color(AppColors.error)),
              onPressed: () {
                if (note.text.trim().isEmpty) {
                  _snack('الملاحظة إلزامية لتوثيق القرار.', error: true);
                  return;
                }
                Navigator.pop(dialogContext, true);
              },
              child: Text(approve ? 'اعتماد' : 'رفض'),
            ),
          ],
        ),
      ),
    );
    final String noteText = note.text.trim();
    note.dispose();
    if (confirmed != true) return;

    setState(() => _busy = true);
    try {
      await _service.decide(
        refund: _isRefund,
        id: item.id,
        status: approve ? 'approved_pending_provider' : 'rejected',
        note: noteText,
      );
      _snack(approve ? 'تم اعتماد الطلب.' : 'تم رفض الطلب.');
      await _load(silent: true);
    } catch (error) {
      // Includes 403 segregation-of-duties when the admin tries to approve their own request.
      _snack(_friendly(error), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _settle(FinanceApprovalItem item) async {
    final TextEditingController reference = TextEditingController();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('تسوية ${item.reference}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                _isRefund
                    ? 'سيُسجَّل تنفيذ الاسترداد نهائياً، ويُحدَّث وضع الدفعة إن كان الاسترداد كاملاً.'
                    : 'سيُخصم المبلغ من محفظة التاجر ويُقيَّد في دفتر الحركات. لا يمكن التراجع — التصحيح بقيود عكسية.',
                style: const TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reference,
                decoration: const InputDecoration(
                  labelText: 'رقم مرجع التحويل / مزود الدفع *',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                if (reference.text.trim().isEmpty) {
                  _snack('رقم المرجع إلزامي للتسوية.', error: true);
                  return;
                }
                Navigator.pop(dialogContext, true);
              },
              child: const Text('تنفيذ'),
            ),
          ],
        ),
      ),
    );
    final String providerReference = reference.text.trim();
    reference.dispose();
    if (confirmed != true) return;

    setState(() => _busy = true);
    try {
      await _service.settle(refund: _isRefund, id: item.id, providerReference: providerReference);
      _snack('تم تنفيذ التسوية بنجاح.');
      await _load(silent: true);
    } catch (error) {
      _snack(_friendly(error), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? const Color(AppColors.error) : const Color(AppColors.success),
      ),
    );
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'pending_approval':
      case 'requested':
        return 'بانتظار الاعتماد';
      case 'approved_pending_provider':
        return 'بانتظار التسوية';
      case 'completed':
        return 'منفّذ';
      case 'rejected':
        return 'مرفوض';
      default:
        return status;
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'completed':
        return const Color(AppColors.success);
      case 'rejected':
        return const Color(AppColors.error);
      case 'approved_pending_provider':
        return const Color(AppColors.brandBurgundy);
      default:
        return const Color(0xFFB7791F);
    }
  }

  String _friendly(Object error) {
    return error.toString().replaceFirst('ApiException', '').replaceFirst(RegExp(r'^\(\d+\):\s*'), '').trim();
  }
}
