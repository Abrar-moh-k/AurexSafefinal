import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../controllers/review_controller.dart';
import '../models/review_model.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/app_async_state.dart';

class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen(
      {super.key, required this.type, required this.itemId, this.controller, this.orderId, this.serviceRequestId});
  final String type;
  final int itemId;
  final int? orderId;
  final int? serviceRequestId;
  final ReviewController? controller;
  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  late final ReviewController _controller;
  late final bool _ownsController;
  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? ReviewController();
    _ownsController = widget.controller == null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.loadFor(type: widget.type, id: widget.itemId));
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
                        AppLocalizations.translate(widget.type == 'product' ? 'تقييمات المنتج' : 'تقييمات الخدمة'),
                        style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF111111)))),
                floatingActionButton: FloatingActionButton.extended(
                    backgroundColor: const Color(0xFFE85D04),
                    foregroundColor: Colors.white,
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    onPressed: _compose,
                    icon: const Icon(Icons.rate_review_outlined),
                    label: Text(AppLocalizations.translate("أضف تقييمك"),
                        style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700))),
                body: _body())));
  }

  Widget _body() {
    if (_controller.isLoading && _controller.reviews.isEmpty) {
      return AppLoadingState(message: AppLocalizations.translate('جارٍ تحميل التقييمات...'));
    }
    if (_controller.status == ReviewStatus.error && _controller.reviews.isEmpty) {
      return AppErrorState(
          message: _controller.errorMessage ?? AppLocalizations.translate('تعذر تحميل التقييمات.'),
          onRetry: () => _controller.loadFor(type: widget.type, id: widget.itemId));
    }
    if (_controller.reviews.isEmpty) {
      return AppEmptyState(
          message: AppLocalizations.translate('لا توجد تقييمات منشورة بعد.'), icon: Icons.rate_review_outlined);
    }
    return RefreshIndicator(
        color: const Color(0xFFE85D04),
        onRefresh: () => _controller.loadFor(type: widget.type, id: widget.itemId),
        child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
            itemCount: _controller.reviews.length,
            itemBuilder: (_, index) => _ReviewCard(item: _controller.reviews[index])));
  }

  Future<void> _compose() async {
    final result = await showDialog<bool>(
        context: context,
        builder: (_) => _ReviewDialog(
            controller: _controller,
            type: widget.type,
            itemId: widget.itemId,
            orderId: widget.orderId,
            serviceRequestId: widget.serviceRequestId));
    if (result == true && mounted) await _controller.loadFor(type: widget.type, id: widget.itemId);
  }
}

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog(
      {required this.controller, required this.type, required this.itemId, this.orderId, this.serviceRequestId});
  final ReviewController controller;
  final String type;
  final int itemId;
  final int? orderId;
  final int? serviceRequestId;
  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _body = TextEditingController();
  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
        textDirection: Directionality.of(context),
        child: AnimatedBuilder(
            animation: widget.controller,
            builder: (_, __) => AlertDialog(
                    backgroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    title: Text(AppLocalizations.translate("أضف تقييمك"),
                        style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 18)),
                    content: Form(
                        key: _formKey,
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(
                                  5,
                                  (index) => IconButton(
                                      onPressed: () => widget.controller.setRating(index + 1),
                                      icon: Icon(
                                          index < widget.controller.selectedRating
                                              ? Icons.star_rounded
                                              : Icons.star_border_rounded,
                                          color: const Color(0xFFE85D04),
                                          size: 28)))),
                          const SizedBox(height: 8),
                          TextFormField(
                              controller: _title,
                              style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                              decoration: InputDecoration(
                                  labelText: AppLocalizations.translate("العنوان"),
                                  labelStyle: const TextStyle(fontFamily: 'Poppins', color: Color(0xFF777777)),
                                  filled: true,
                                  fillColor: const Color(0xFFF8F9FA),
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(13),
                                      borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
                                  enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(13),
                                      borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
                                  focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(13),
                                      borderSide: const BorderSide(color: Color(0xFFE85D04), width: 1.5)))),
                          const SizedBox(height: 12),
                          TextFormField(
                              controller: _body,
                              maxLines: 4,
                              style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                              decoration: InputDecoration(
                                  labelText: AppLocalizations.translate("اكتب تجربتك"),
                                  labelStyle: const TextStyle(fontFamily: 'Poppins', color: Color(0xFF777777)),
                                  filled: true,
                                  fillColor: const Color(0xFFF8F9FA),
                                  alignLabelWithHint: true,
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(13),
                                      borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
                                  enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(13),
                                      borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
                                  focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(13),
                                      borderSide: const BorderSide(color: Color(0xFFE85D04), width: 1.5))),
                              validator: (value) =>
                                  value?.trim().isEmpty ?? true ? AppLocalizations.translate('اكتب تعليقك') : null)
                        ])),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context),
                          style: TextButton.styleFrom(foregroundColor: const Color(0xFF777777)),
                          child:
                              Text(AppLocalizations.translate("إلغاء"), style: const TextStyle(fontFamily: 'Poppins'))),
                      ElevatedButton(
                          onPressed: _save,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFE85D04),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: Text(AppLocalizations.translate("إرسال"),
                              style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700)))
                    ])));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await widget.controller.create(
        type: widget.type,
        itemId: widget.itemId,
        body: _body.text,
        title: _title.text,
        orderId: widget.orderId,
        serviceRequestId: widget.serviceRequestId);
    if (mounted) Navigator.pop(context, ok);
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.item});
  final ReviewModel item;
  @override
  Widget build(BuildContext context) {
    final initial = item.customerName.isEmpty ? 'ع' : item.customerName.substring(0, 1);
    return Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5E7EB)),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 2)),
          ],
        ),
        child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                CircleAvatar(
                    backgroundColor: const Color(0xFFFFF4EC),
                    child: Text(initial,
                        style: const TextStyle(
                            color: Color(0xFFE85D04), fontWeight: FontWeight.w700, fontFamily: 'Poppins'))),
                const SizedBox(width: 12),
                Expanded(
                    child: Text(item.customerName,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Poppins',
                            fontSize: 14,
                            color: Color(0xFF111111)))),
                Row(
                    children: List.generate(
                        5,
                        (index) => Icon(index < item.rating ? Icons.star_rounded : Icons.star_border_rounded,
                            size: 16, color: const Color(0xFFE85D04))))
              ]),
              if (item.title != null && item.title!.isNotEmpty)
                Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(item.title!,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            color: Color(0xFF111111)))),
              if (item.body != null)
                Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(item.body!,
                        style: const TextStyle(
                            height: 1.5, fontFamily: 'Poppins', fontSize: 12, color: Color(0xFF777777)))),
              if (item.createdAt != null)
                Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text('${item.createdAt!.day}/${item.createdAt!.month}/${item.createdAt!.year}',
                        style: const TextStyle(
                            fontSize: 10,
                            color: Color(0xFF9CA3AF),
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w500)))
            ])));
  }
}
