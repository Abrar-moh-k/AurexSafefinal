import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../../models/delivery_model.dart';
import '../../services/delivery_service.dart';
import '../support/screens/support_center_screen.dart';

class DeliveryChatbotScreen extends StatefulWidget {
  const DeliveryChatbotScreen({super.key, required this.service});

  final DeliveryService service;

  @override
  State<DeliveryChatbotScreen> createState() => _DeliveryChatbotScreenState();
}

class _DeliveryChatbotScreenState extends State<DeliveryChatbotScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final List<DeliveryChatMessage> _messages = [];
  bool _loading = true;
  bool _sending = false;
  String? _error;

  static const _quickPrompts = [
    'ما هي مهامي الحالية؟',
    'كيف أؤكد التسليم برمز OTP؟',
    'كم أرباحي ومستحقاتي اليوم؟',
    'العميل لا يرد على الهاتف',
    'مشكلة استلام الطلب من التاجر',
    'أريد التحدث مع موظف الدعم',
  ];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final history = await widget.service.chatbotHistory();
      if (!mounted) return;
      setState(() {
        _messages
          ..clear()
          ..addAll(history);
      });
      _scrollToBottom();
    } catch (e) {
      if (mounted)
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _controller.text).trim();
    if (text.isEmpty || _sending) return;
    _controller.clear();

    setState(() {
      _sending = true;
      _error = null;
      _messages.add(DeliveryChatMessage(
          id: -DateTime.now().millisecondsSinceEpoch,
          sender: 'delivery',
          body: text));
    });
    _scrollToBottom();

    try {
      final reply = await widget.service.sendChatbotMessage(text);
      if (mounted) {
        setState(() => _messages.add(reply));
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 100,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('مساعد المندوب الذكي'),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                  builder: (_) =>
                      DeliverySupportCenterScreen(service: widget.service)),
            ),
            icon: const Icon(Icons.support_agent_rounded,
                color: AppColors.softLilac, size: 18),
            label: const Text('دعم بشري',
                style: TextStyle(color: AppColors.softLilac)),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Quick prompts strip
            SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md, vertical: 6),
                itemCount: _quickPrompts.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(width: AppSpacing.xs),
                itemBuilder: (_, idx) => ActionChip(
                  label: Text(_quickPrompts[idx]),
                  onPressed: _sending ? null : () => _send(_quickPrompts[idx]),
                ),
              ),
            ),
            if (_error != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md, vertical: 4),
                padding: const EdgeInsets.all(AppSpacing.xs),
                decoration: BoxDecoration(
                  color: tokens.dangerSurface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(_error!,
                    style: TextStyle(color: tokens.danger, fontSize: 12.5)),
              ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _messages.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.xl),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 68,
                                  height: 68,
                                  decoration: BoxDecoration(
                                    color: tokens.infoSurface,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Icon(Icons.smart_toy_outlined,
                                      size: 34, color: tokens.info),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Text(
                                  'مساعد AurexSafe الميداني',
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  'اسألني عن مهامك، إجراءات OTP رباعي الأرقام، أرباحك، أو خطوات التعامل مع المشكلات الميدانية.',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: tokens.mutedText),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.all(AppSpacing.md),
                          itemCount: _messages.length,
                          itemBuilder: (_, idx) {
                            final msg = _messages[idx];
                            final isBot = msg.isBot;
                            return Align(
                              alignment: isBot
                                  ? AlignmentDirectional.centerStart
                                  : AlignmentDirectional.centerEnd,
                              child: Container(
                                margin: const EdgeInsets.only(
                                    bottom: AppSpacing.sm),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 10),
                                constraints: BoxConstraints(
                                    maxWidth:
                                        MediaQuery.sizeOf(context).width * 0.8),
                                decoration: BoxDecoration(
                                  color: isBot
                                      ? (isDark
                                          ? AppColors.darkSurfaceAlt
                                          : AppColors.lightLilac)
                                      : (isDark
                                          ? AppColors.softLilac
                                          : AppColors.matteCharcoal),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(
                                  msg.body,
                                  style: TextStyle(
                                    color: isBot
                                        ? Theme.of(context)
                                            .colorScheme
                                            .onSurface
                                        : (isDark
                                            ? AppColors.matteCharcoal
                                            : AppColors.pureWhite),
                                    height: 1.45,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
            ),
            // Input Bar
            Container(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.md),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                border: Border(top: BorderSide(color: tokens.borderSubtle)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'اكتب سؤالك الميداني هنا...',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(52, 52),
                      padding: EdgeInsets.zero,
                    ),
                    onPressed: _sending ? null : () => _send(),
                    child: _sending
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.2))
                        : const Icon(Icons.send_rounded),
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
