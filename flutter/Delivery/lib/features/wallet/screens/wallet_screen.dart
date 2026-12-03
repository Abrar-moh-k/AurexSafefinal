import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../models/delivery_model.dart';
import '../../../models/delivery_ops_models.dart';
import '../../../services/delivery_service.dart';
import '../payout_intent.dart';

/// Wallet + payout requests.
///
/// The server calculates the withdrawable net amount and allocation holds.
/// COD earnings are held; this is not a ledger of cash collected from customers.
class DeliveryWalletScreen extends StatefulWidget {
  const DeliveryWalletScreen(
      {super.key, required this.service, this.intentStore});

  final DeliveryService service;
  final PayoutIntentStore? intentStore;

  @override
  State<DeliveryWalletScreen> createState() => _DeliveryWalletScreenState();
}

class _DeliveryWalletScreenState extends State<DeliveryWalletScreen> {
  EarningsSummary? _summary;
  WalletSummary? _wallet;
  List<WalletTransaction> _transactions = <WalletTransaction>[];
  List<DeliveryPayoutModel> _payouts = <DeliveryPayoutModel>[];
  bool _loading = true;
  bool _requesting = false;
  String? _error;
  String? _payoutScope;
  int? _payoutUserId;
  PayoutIntent? _pendingIntent;
  late final DurablePayoutCoordinator _coordinator;

  @override
  void initState() {
    super.initState();
    _coordinator = DurablePayoutCoordinator(
      store: widget.intentStore ?? SecurePayoutIntentStore(),
      send: (intent) => widget.service.requestPayout(
        amount: intent.amount,
        method: intent.method,
        idempotencyKey: intent.key,
        expectedUserId: intent.userId,
      ),
    );
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait(<Future<dynamic>>[
        widget.service.earningsSummary(),
        widget.service.wallet(),
        widget.service.transactions(),
        widget.service.payouts(),
        widget.service.me(),
      ]);
      final profile = results[4] as DeliveryDriverProfile;
      if (profile.id <= 0) {
        throw StateError('تعذر التحقق من هوية الحساب قبل التحويل.');
      }
      final scope = '${widget.service.payoutScopeBaseUrl}|user:${profile.id}';
      final pending = await _coordinator.pending(scope);
      if (pending != null && pending.userId != profile.id) {
        throw StateError(
            'مرجع التحويل المحفوظ مرتبط بحساب مختلف؛ تواصل مع الدعم.');
      }
      if (!mounted) return;
      setState(() {
        _summary = results[0] as EarningsSummary;
        _wallet = results[1] as WalletSummary;
        _transactions = results[2] as List<WalletTransaction>;
        _payouts = results[3] as List<DeliveryPayoutModel>;
        _payoutScope = scope;
        _payoutUserId = profile.id;
        _pendingIntent = pending;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _requestPayout() async {
    final summary = _summary;
    if (summary == null ||
        _payoutScope == null ||
        _payoutUserId == null ||
        _requesting) return;
    if (_pendingIntent != null) {
      await _sendPayout();
      return;
    }

    if (summary.reconciliationRequired) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الرصيد يحتاج مراجعة مالية قبل السحب.')),
      );
      return;
    }
    if (summary.availableBalance < summary.payoutMin) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                'الحد الأدنى للتحويل ${summary.payoutMin.toStringAsFixed(0)} ريال.')),
      );
      return;
    }
    if (_wallet?.hasPayoutMethod != true ||
        !const {'bank_transfer', 'wallet', 'cash_pickup'}
            .contains(_wallet?.payoutMethod)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('أضف طريقة استلام الأرباح من شاشة الملف الشخصي أولًا.')),
      );
      return;
    }

    final amountController = TextEditingController(
        text: summary.availableBalance.toStringAsFixed(2));
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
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
            Text('طلب تحويل الأرباح',
                style: AppTheme.sectionTitle
                    .copyWith(color: AppPalette.textPrimary(context))),
            const SizedBox(height: AppTheme.s8),
            Text(
              'المتاح للتحويل: ${summary.availableBalance.toStringAsFixed(2)} ${summary.currency}. '
              'الحد الأدنى ${summary.payoutMin.toStringAsFixed(0)}.',
              style: AppTheme.secondary
                  .copyWith(color: AppPalette.textMuted(context)),
            ),
            if (summary.codEarningsHeld > 0) ...[
              const SizedBox(height: AppTheme.s8),
              Container(
                padding: const EdgeInsets.all(AppTheme.s12),
                decoration: BoxDecoration(
                    color: AppTheme.warningTint,
                    borderRadius: BorderRadius.circular(12)),
                child: Text(
                  'أرباح طلبات الدفع عند الاستلام المعلقة: ${summary.codEarningsHeld.toStringAsFixed(2)} ريال؛ التسوية النقدية غير متاحة بعد.',
                  style: AppTheme.caption.copyWith(color: AppTheme.warning),
                ),
              ),
            ],
            const SizedBox(height: AppTheme.s16),
            LabeledField(
              label: 'المبلغ',
              child: TextField(
                controller: amountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(hintText: '0.00'),
              ),
            ),
            const SizedBox(height: AppTheme.s20),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('تأكيد الطلب'),
            ),
          ],
        ),
      ),
    );

    final enteredAmount = amountController.text.trim();
    amountController.dispose();
    if (!mounted || confirmed != true) return;

    if (!RegExp(r'^\d{1,10}(?:\.\d{1,2})?$').hasMatch(enteredAmount)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('أدخل مبلغًا صحيحًا بمنزلتين عشريتين كحد أقصى.')));
      return;
    }
    final parts = enteredAmount.split('.');
    final amountCents = int.parse(parts[0]) * 100 +
        int.parse((parts.length == 2 ? parts[1] : '').padRight(2, '0'));
    if (amountCents < (summary.payoutMin * 100).round() ||
        amountCents > (summary.availableBalance * 100).round()) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('المبلغ خارج الرصيد المتاح أو أقل من الحد الأدنى.')));
      return;
    }
    await _sendPayout(amountCents: amountCents, method: _wallet!.payoutMethod!);
  }

  /// A retry intentionally bypasses current balance/method checks: the server
  /// must return the original result for the exact same stored request.
  Future<void> _sendPayout({int? amountCents, String? method}) async {
    final scope = _payoutScope;
    final userId = _payoutUserId;
    if (scope == null || userId == null || _requesting) return;
    setState(() => _requesting = true);
    try {
      final payout = amountCents == null
          ? await _coordinator.retry(scope, userId: userId)
          : await _coordinator.begin(scope,
              userId: userId, amountCents: amountCents, method: method!);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                'تم التحقق من طلب التحويل #${payout.id}؛ حالته ${payout.statusLabel}.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
            'لم تتأكد نتيجة الطلب. أعد التحقق بالمرجع نفسه أو تواصل مع الدعم. $e'),
      ));
    } finally {
      if (mounted) {
        await _load();
        if (mounted) setState(() => _requesting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'المحفظة والأرباح',
      refresh: _load,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? AppErrorState(message: _error!, onRetry: _load)
              : ListView(
                  children: [
                    _balanceCard(),
                    if (_pendingIntent != null) ...[
                      const SizedBox(height: AppTheme.s16),
                      AppCard(
                        child: Text(
                          'يوجد طلب تحويل بمبلغ ${_pendingIntent!.amount.toStringAsFixed(2)} لم تتأكد نتيجته. '
                          'أعد التحقق من الطلب السابق فقط، أو تواصل مع الدعم؛ لا تنشئ طلباً آخر.',
                          style: AppTheme.secondary
                              .copyWith(color: AppTheme.warning),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppTheme.s16),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _requesting ? null : _requestPayout,
                            icon: const Icon(Icons.account_balance_outlined,
                                size: 18),
                            label: Text(_pendingIntent == null
                                ? 'طلب تحويل'
                                : 'إعادة التحقق من الطلب السابق'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTheme.s24),
                    const SectionHeader(title: 'آخر الحركات المالية'),
                    if (_transactions.isEmpty)
                      AppCard(
                        child: Text(
                          'لا توجد حركات مالية بعد. تُسجَّل الأرباح تلقائيًا بعد كل تسليم مكتمل.',
                          style: AppTheme.secondary
                              .copyWith(color: AppPalette.textMuted(context)),
                        ),
                      )
                    else
                      ..._transactions.take(20).map((tx) => Padding(
                            padding: const EdgeInsets.only(bottom: AppTheme.s8),
                            child: AppCard(
                              child: Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: (tx.isCredit
                                              ? const Color(0xFF0F8A5F)
                                              : AppTheme.danger)
                                          .withOpacity(0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      tx.isCredit
                                          ? Icons.south_west_rounded
                                          : Icons.north_east_rounded,
                                      size: 18,
                                      color: tx.isCredit
                                          ? const Color(0xFF0F8A5F)
                                          : AppTheme.danger,
                                    ),
                                  ),
                                  const SizedBox(width: AppTheme.s12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          tx.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTheme.cardTitle.copyWith(
                                              color: AppPalette.textPrimary(
                                                  context)),
                                        ),
                                        Text(
                                          _date(tx.occurredAt),
                                          style: AppTheme.caption.copyWith(
                                              color: AppPalette.textMuted(
                                                  context)),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${tx.isCredit ? '+' : ''}${tx.amount.toStringAsFixed(2)}',
                                    style: AppTheme.cardTitle.copyWith(
                                      color: tx.isCredit
                                          ? const Color(0xFF0F8A5F)
                                          : AppTheme.danger,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )),
                    const SizedBox(height: AppTheme.s24),
                    const SectionHeader(title: 'طلبات التحويل'),
                    if (_payouts.isEmpty)
                      AppCard(
                        child: Text(
                          'لم تُرسل طلب تحويل بعد.',
                          style: AppTheme.secondary
                              .copyWith(color: AppPalette.textMuted(context)),
                        ),
                      )
                    else
                      ..._payouts.map((payout) => Padding(
                            padding: const EdgeInsets.only(bottom: AppTheme.s8),
                            child: AppCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'طلب #${payout.id}',
                                          style: AppTheme.cardTitle.copyWith(
                                              color: AppPalette.textPrimary(
                                                  context)),
                                        ),
                                      ),
                                      StatusPill(
                                          label: payout.statusLabel,
                                          status: payout.status),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'المبلغ ${payout.amount.toStringAsFixed(2)} • الصافي ${payout.netAmount.toStringAsFixed(2)} (رسوم ${payout.fee.toStringAsFixed(2)})',
                                    style: AppTheme.caption.copyWith(
                                        color: AppPalette.textMuted(context)),
                                  ),
                                  if (payout.failureReason?.isNotEmpty == true)
                                    Text(
                                      'سبب الرفض: ${payout.failureReason}',
                                      style: AppTheme.caption
                                          .copyWith(color: AppTheme.danger),
                                    ),
                                ],
                              ),
                            ),
                          )),
                  ],
                ),
    );
  }

  Widget _balanceCard() {
    final summary = _summary;
    if (summary == null) return const SizedBox.shrink();

    return AppCard(
      padding: const EdgeInsets.all(AppTheme.s20),
      color: AppPalette.surfaceAlt(context),
      borderColor: AppPalette.surfaceAlt(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'الرصيد المتاح للتحويل',
            style: AppTheme.secondary
                .copyWith(color: AppPalette.textMuted(context)),
          ),
          const SizedBox(height: 4),
          Text(
            '${summary.availableBalance.toStringAsFixed(2)} ${summary.currency}',
            style: AppTheme.screenTitle
                .copyWith(color: AppPalette.textPrimary(context), fontSize: 30),
          ),
          if (summary.reconciliationRequired) ...[
            const SizedBox(height: AppTheme.s8),
            Text('الرصيد يحتاج مراجعة مالية قبل السحب.',
                style: AppTheme.caption.copyWith(color: AppTheme.warning)),
          ],
          if (summary.codEarningsHeld > 0) ...[
            const SizedBox(height: AppTheme.s8),
            Text(
                'أرباح الدفع عند الاستلام معلقة: ${summary.codEarningsHeld.toStringAsFixed(2)} ${summary.currency}.',
                style: AppTheme.caption.copyWith(color: AppTheme.warning)),
          ],
          if (summary.pendingPaymentEarnings > 0) ...[
            const SizedBox(height: AppTheme.s8),
            Text(
                'أرباح بانتظار تأكيد الدفع: ${summary.pendingPaymentEarnings.toStringAsFixed(2)} ${summary.currency}.',
                style: AppTheme.caption.copyWith(color: AppTheme.warning)),
          ],
          if (summary.campaignRewardsWithdrawable == false) ...[
            const SizedBox(height: AppTheme.s8),
            Text('مكافآت الحملات لا تدخل في الرصيد القابل للسحب حالياً.',
                style: AppTheme.caption
                    .copyWith(color: AppPalette.textMuted(context))),
          ],
          const SizedBox(height: AppTheme.s16),
          Wrap(
            spacing: AppTheme.s16,
            runSpacing: AppTheme.s8,
            children: [
              _metric('اليوم', summary.today),
              _metric('هذا الأسبوع', summary.week),
              _metric('هذا الشهر', summary.month),
              _metric('مستحق', summary.pending),
              _metric('محوّل', summary.paid),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metric(String label, double value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: AppTheme.caption
                .copyWith(color: AppPalette.textMuted(context))),
        Text(
          value.toStringAsFixed(2),
          style: AppTheme.cardTitle
              .copyWith(color: AppPalette.textPrimary(context)),
        ),
      ],
    );
  }

  static String _date(DateTime? date) {
    if (date == null) return '';
    final local = date.toLocal();
    return '${local.year}/${local.month.toString().padLeft(2, '0')}/${local.day.toString().padLeft(2, '0')}';
  }
}
