import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/app_async_state.dart';
import '../controllers/payment_controller.dart';

import '../../../core/localization/app_localizations.dart';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key, required this.orderId, this.provider = 'cash_on_delivery', this.controller});

  final int orderId;
  final String provider;
  final PaymentController? controller;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  late final PaymentController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? PaymentController();
    _ownsController = widget.controller == null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.load(widget.orderId);
    });
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: Directionality.of(context),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, __) => Scaffold(
          backgroundColor: const Color(0xFFF8F9FA),
          appBar: AppBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19, color: Color(0xFF111111)),
            ),
            title: Text(
              AppLocalizations.translate('الدفع'),
              style: const TextStyle(
                  fontFamily: 'Poppins', fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF111111)),
            ),
          ),
          body: _body(context),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_controller.isLoading && _controller.payment == null) {
      return AppLoadingState(message: AppLocalizations.translate('جارٍ تحميل حالة الدفع...'));
    }

    if (_controller.status == PaymentStatus.error && _controller.payment == null && !_controller.hasPendingIntent) {
      return AppErrorState(
        message: AppLocalizations.translate(_controller.errorMessage ?? 'تعذر تحميل حالة الدفع.'),
        onRetry: () => _controller.load(widget.orderId),
      );
    }

    final payment = _controller.payment;
    final selectedProvider = payment?.requestedProvider ?? _controller.pendingProvider ?? widget.provider;
    final isBankTransfer = selectedProvider == 'bank_transfer';
    final isOnlineGateway = selectedProvider == 'online_gateway';
    final providerTitle = isBankTransfer ? 'التحويل البنكي' : (isOnlineGateway ? 'الدفع الإلكتروني' :
        (selectedProvider == 'cash_on_delivery' ? 'الدفع عند الاستلام' : 'طريقة دفع أخرى'));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE5E7EB)),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 2)),
            ],
          ),
          child: Column(
            children: [
              CircleAvatar(
                radius: 34,
                backgroundColor: const Color(0xFFE85D04).withOpacity(0.1),
                child: Icon(
                  isBankTransfer ? Icons.account_balance_outlined : (isOnlineGateway ? Icons.credit_card : Icons.local_shipping_outlined),
                  size: 34,
                  color: const Color(0xFFE85D04),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                AppLocalizations.translate(providerTitle),
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700, fontFamily: 'Poppins', color: Color(0xFF111111)),
              ),
              const SizedBox(height: 6),
              Text(
                payment == null
                    ? AppLocalizations.translate(_controller.hasPendingIntent
                        ? 'لا توجد حالة مؤكدة لهذه المحاولة حتى الآن.'
                        : 'لم تبدأ عملية الدفع لهذا الطلب بعد.')
                    : '${AppLocalizations.translate('الحالة')}: ${_status(payment.status, payment.requestedProvider ?? payment.provider)}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontFamily: 'Poppins', color: Color(0xFF777777), fontSize: 13),
              ),
              if (payment != null) ...[
                const SizedBox(height: 12),
                Text(
                  '${payment.amount.toStringAsFixed(2)} ${payment.currency}',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'Poppins',
                    color: Color(0xFFE85D04),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (_controller.errorMessage != null) ...[
          Text(AppLocalizations.translate(_controller.errorMessage!),
              textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFB42318))),
          const SizedBox(height: 12),
        ],
        if (_controller.hasPendingIntent) ...[
          Text(
            AppLocalizations.translate('توجد محاولة دفع محفوظة لم تتأكد نتيجتها. أعد التحقق بالمرجع نفسه ولا تبدأ محاولة أخرى قبل مراجعة الحالة.'),
            textAlign: TextAlign.center,
          ),
          if (payment != null)
            Text(AppLocalizations.translate('الحالة المعروضة لأحدث عملية على الخادم وقد تختلف عن المحاولة المحفوظة.'),
                textAlign: TextAlign.center),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: _controller.canInitiate ? () => _initiate(context) : null,
            icon: const Icon(Icons.refresh),
            label: Text(AppLocalizations.translate('إعادة التحقق من محاولة الدفع')),
          ),
        ],
        if (payment != null && payment.requestedProvider == 'online_gateway' && payment.status == 'initiated') ...[
          Text(AppLocalizations.translate('تسجيل المحاولة لا يثبت إتمام الدفع؛ راجع حالتها مع الدعم عند عدم وضوح النتيجة.'),
              textAlign: TextAlign.center),
          const SizedBox(height: 12),
        ],
        if (payment == null && !_controller.hasPendingIntent)
          ElevatedButton.icon(
            onPressed: _controller.canInitiate ? () => _initiate(context) : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE85D04),
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(50),
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: _controller.isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.check_circle_outline_rounded, size: 18),
            label: Text(
              _controller.isLoading
                  ? AppLocalizations.translate('جارٍ تجهيز الدفع...')
                  : AppLocalizations.translate(
                      isBankTransfer ? 'تسجيل محاولة التحويل للمراجعة' : (isOnlineGateway ? 'بدء محاولة الدفع الإلكتروني' : 'تأكيد الدفع عند الاستلام')),
              style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 15),
            ),
          ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => Navigator.of(context).pushReplacementNamed(
            AppRoutes.orderTracking,
            arguments: widget.orderId,
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFE85D04),
            side: const BorderSide(color: Color(0xFFE85D04), width: 1.5),
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: Text(
            AppLocalizations.translate('متابعة الطلب'),
            style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 15),
          ),
        ),
      ],
    );
  }

  Future<void> _initiate(BuildContext context) async {
    final ok = await _controller.initiate(widget.orderId, provider: widget.provider);
    if (!ok || !context.mounted) return;
    // A replay may already be failed, paid, or refunded; do not announce a
    // successful transfer or payment solely because a receipt was returned.
    const message = 'تم تحديث حالة محاولة الدفع؛ راجع التفاصيل.';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppLocalizations.translate(message),
          style: const TextStyle(fontFamily: 'Poppins'),
        ),
        backgroundColor: const Color(0xFF111111),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

String _status(String value, String provider) {
  final labels = <String, String>{
    'initiated': 'تم البدء',
    'pending': provider == 'bank_transfer' ? 'بانتظار مراجعة التحويل' : (provider == 'online_gateway' ? 'قيد المعالجة' : 'بانتظار الاستلام'),
    'paid': 'مدفوع',
    'failed': 'فشل',
    'cancelled': 'ملغى',
    'refunded': 'مسترد',
  };
  return AppLocalizations.translate(labels[value] ?? value);
}
