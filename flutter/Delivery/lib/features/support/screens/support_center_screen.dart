import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../models/delivery_ops_models.dart';
import '../../../services/delivery_service.dart';

/// Support + complaint centre. Creates real tickets in the DB (visible in the
/// Admin Web) and keeps a threaded conversation with the support agent.
class DeliverySupportCenterScreen extends StatefulWidget {
  const DeliverySupportCenterScreen({super.key, required this.service});

  final DeliveryService service;

  @override
  State<DeliverySupportCenterScreen> createState() =>
      _DeliverySupportCenterScreenState();
}

class _DeliverySupportCenterScreenState
    extends State<DeliverySupportCenterScreen> {
  static const Map<String, String> _categories = <String, String>{
    'order_issue': 'مشكلة في التوصيلة',
    'customer_issue': 'مشكلة مع العميل',
    'payment': 'مشكلة في الأرباح',
    'app_bug': 'خلل في التطبيق',
    'account': 'الحساب',
    'safety': 'أمان',
    'other': 'أخرى',
  };

  List<DeliveryTicketModel> _tickets = <DeliveryTicketModel>[];
  bool _loading = true;
  String? _error;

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
      final tickets = await widget.service.tickets();
      if (!mounted) return;
      setState(() => _tickets = tickets);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _createTicket() async {
    final subjectController = TextEditingController();
    final descriptionController = TextEditingController();
    var category = 'order_issue';

    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: AppTheme.s20,
                right: AppTheme.s20,
                top: AppTheme.s20,
                bottom: MediaQuery.viewInsetsOf(context).bottom + AppTheme.s20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('تذكرة دعم جديدة',
                        style: AppTheme.sectionTitle
                            .copyWith(color: AppPalette.textPrimary(context))),
                    const SizedBox(height: AppTheme.s16),
                    LabeledField(
                      label: 'التصنيف',
                      child: DropdownButtonFormField<String>(
                        value: category,
                        items: _categories.entries
                            .map((entry) => DropdownMenuItem(
                                value: entry.key, child: Text(entry.value)))
                            .toList(),
                        onChanged: (value) =>
                            setSheetState(() => category = value ?? category),
                      ),
                    ),
                    const SizedBox(height: AppTheme.s12),
                    LabeledField(
                      label: 'الموضوع',
                      child: TextField(
                        controller: subjectController,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                            hintText: 'ملخص قصير للمشكلة'),
                      ),
                    ),
                    const SizedBox(height: AppTheme.s12),
                    LabeledField(
                      label: 'التفاصيل',
                      child: TextField(
                        controller: descriptionController,
                        maxLines: 5,
                        minLines: 3,
                        decoration: const InputDecoration(
                            hintText:
                                'اشرح ما حدث بالتفصيل، واذكر رقم التوصيلة إن وُجد.'),
                      ),
                    ),
                    const SizedBox(height: AppTheme.s20),
                    FilledButton(
                      onPressed: () {
                        if (subjectController.text.trim().length < 4 ||
                            descriptionController.text.trim().length < 10) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text(
                                    'أدخل موضوعًا وتفاصيل كافية للتذكرة.')),
                          );
                          return;
                        }
                        Navigator.pop(context, true);
                      },
                      child: const Text('إرسال التذكرة'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (created != true) return;

    try {
      await widget.service.createTicket(
        category: category,
        subject: subjectController.text,
        description: descriptionController.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم إنشاء التذكرة وسيتم الرد عليك.')));
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      subjectController.dispose();
      descriptionController.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'مركز الدعم والشكاوى',
      refresh: _load,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createTicket,
        backgroundColor: AppPalette.primary(context),
        foregroundColor:
            AppPalette.isDark(context) ? AppTheme.matteCharcoal : Colors.white,
        icon: const Icon(Icons.add_comment_outlined),
        label: const Text('تذكرة جديدة'),
      ),
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? AppErrorState(message: _error!, onRetry: _load)
              : _tickets.isEmpty
                  ? AppEmptyState(
                      icon: Icons.support_agent_rounded,
                      title: 'لا توجد تذاكر',
                      message:
                          'افتح تذكرة عند أي مشكلة في التوصيلة أو العميل أو الأرباح، وسيتم الرد من فريق الدعم.',
                      action: FilledButton(
                          onPressed: _createTicket,
                          child: const Text('فتح تذكرة')),
                    )
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: 96),
                      itemCount: _tickets.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppTheme.s8),
                      itemBuilder: (context, index) {
                        final ticket = _tickets[index];
                        return AppCard(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => _TicketThreadScreen(
                                  service: widget.service, ticketId: ticket.id),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      ticket.subject,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTheme.cardTitle.copyWith(
                                          color:
                                              AppPalette.textPrimary(context)),
                                    ),
                                  ),
                                  StatusPill(
                                      label: ticket.statusLabel,
                                      status: ticket.status),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${ticket.ticketNumber} • ${ticket.categoryLabel}',
                                style: AppTheme.caption.copyWith(
                                    color: AppPalette.textMuted(context)),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                ticket.description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.secondary.copyWith(
                                    color: AppPalette.textMuted(context)),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
    );
  }
}

class _TicketThreadScreen extends StatefulWidget {
  const _TicketThreadScreen({required this.service, required this.ticketId});

  final DeliveryService service;
  final int ticketId;

  @override
  State<_TicketThreadScreen> createState() => _TicketThreadScreenState();
}

class _TicketThreadScreenState extends State<_TicketThreadScreen> {
  final TextEditingController _controller = TextEditingController();
  DeliveryTicketModel? _ticket;
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final ticket = await widget.service.ticketDetail(widget.ticketId);
      if (!mounted) return;
      setState(() => _ticket = ticket);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    try {
      await widget.service.replyTicket(widget.ticketId, text);
      _controller.clear();
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ticket = _ticket;
    return Scaffold(
      appBar: AppBar(title: Text(ticket?.ticketNumber ?? 'التذكرة')),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? AppErrorState(message: _error!, onRetry: _load)
                : Column(
                    children: [
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.all(AppTheme.s16),
                          children: [
                            AppCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          ticket!.subject,
                                          style: AppTheme.cardTitle.copyWith(
                                              color: AppPalette.textPrimary(
                                                  context)),
                                        ),
                                      ),
                                      StatusPill(
                                          label: ticket.statusLabel,
                                          status: ticket.status),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(ticket.description,
                                      style: AppTheme.body.copyWith(
                                          color:
                                              AppPalette.textMuted(context))),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppTheme.s16),
                            ...ticket.messages.map((message) => Align(
                                  alignment: message.senderType == 'driver'
                                      ? AlignmentDirectional.centerEnd
                                      : AlignmentDirectional.centerStart,
                                  child: Container(
                                    constraints: BoxConstraints(
                                        maxWidth:
                                            MediaQuery.sizeOf(context).width *
                                                0.78),
                                    margin: const EdgeInsets.only(
                                        bottom: AppTheme.s8),
                                    padding: const EdgeInsets.all(AppTheme.s12),
                                    decoration: BoxDecoration(
                                      color: message.senderType == 'driver'
                                          ? AppPalette.primary(context)
                                          : AppPalette.surfaceAlt(context),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Text(
                                      message.message,
                                      style: AppTheme.body.copyWith(
                                        color: message.senderType == 'driver'
                                            ? (AppPalette.isDark(context)
                                                ? AppTheme.matteCharcoal
                                                : Colors.white)
                                            : AppPalette.textPrimary(context),
                                      ),
                                    ),
                                  ),
                                )),
                          ],
                        ),
                      ),
                      if (ticket.status != 'closed')
                        Container(
                          padding: EdgeInsets.fromLTRB(
                            AppTheme.s16,
                            AppTheme.s8,
                            AppTheme.s16,
                            MediaQuery.viewInsetsOf(context).bottom +
                                AppTheme.s8,
                          ),
                          decoration: BoxDecoration(
                            color: AppPalette.surface(context),
                            border: Border(
                                top: BorderSide(
                                    color: AppPalette.border(context))),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _controller,
                                  minLines: 1,
                                  maxLines: 4,
                                  textInputAction: TextInputAction.send,
                                  onSubmitted: (_) => _send(),
                                  decoration: const InputDecoration(
                                      hintText: 'اكتب ردك...'),
                                ),
                              ),
                              const SizedBox(width: AppTheme.s8),
                              IconButton.filled(
                                onPressed: _sending ? null : _send,
                                icon: _sending
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2))
                                    : const Icon(Icons.send_rounded, size: 18),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
      ),
    );
  }
}
