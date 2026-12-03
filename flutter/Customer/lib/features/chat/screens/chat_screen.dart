import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../controllers/chat_controller.dart';
import '../models/chat_model.dart';

import '../../../core/localization/app_localizations.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen(
      {super.key, required this.vendorId, this.threadId, this.orderId, this.serviceRequestId, this.controller});
  final int vendorId;
  final int? threadId;
  final int? orderId;
  final int? serviceRequestId;
  final ChatController? controller;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final ChatController _controller;
  late final bool _ownsController;
  final scrollController = ScrollController();
  Timer? _pollTimer;
  int _lastMessageId = 0;

  /// Vendor replies arrive while the customer keeps the screen open. Until a
  /// realtime channel exists, poll the same authorised endpoint the manual
  /// refresh action uses. Polling stops while a message is being sent and the
  /// timer is always cancelled in [dispose].
  static const _pollInterval = Duration(seconds: 15);

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ??
        ChatController(
            vendorId: widget.vendorId,
            threadId: widget.threadId,
            orderId: widget.orderId,
            serviceRequestId: widget.serviceRequestId);
    _ownsController = widget.controller == null;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _controller.load();
      _rememberLastMessage();
      _startPolling();
    });
  }

  void _rememberLastMessage() {
    final messages = _controller.thread?.messages;
    if (messages != null && messages.isNotEmpty) {
      _lastMessageId = messages.last.id;
    }
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(_pollInterval, (_) => _poll());
  }

  Future<void> _poll() async {
    if (!mounted || _controller.isSending || _controller.thread == null) return;
    await _controller.refreshThread();
    if (!mounted) return;
    final messages = _controller.thread?.messages;
    if (messages != null && messages.isNotEmpty && messages.last.id != _lastMessageId) {
      _rememberLastMessage();
      if (scrollController.hasClients) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    scrollController.dispose();
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => Scaffold(
          backgroundColor: const Color(0xFFF8F9FA),
          appBar: _appBar(),
          body: _body(context),
        ),
      );

  PreferredSizeWidget _appBar() {
    final vendor = _controller.thread?.vendor ?? <String, dynamic>{};
    return AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      titleSpacing: 0,
      leading: IconButton(
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19, color: Color(0xFF111111)),
      ),
      title: Row(children: [
        CircleAvatar(
            backgroundColor: const Color(0xFFE85D04).withOpacity(0.1),
            backgroundImage:
                vendor['logo_url']?.toString().isNotEmpty == true ? NetworkImage(vendor['logo_url'].toString()) : null,
            child: vendor['logo_url']?.toString().isNotEmpty == true
                ? null
                : const Icon(Icons.storefront_outlined, color: Color(0xFFE85D04))),
        const SizedBox(width: 10),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            vendor['name']?.toString() ?? 'المحادثة',
            style: const TextStyle(
                fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF111111), fontFamily: 'Poppins'),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: vendor['online'] == true ? Colors.green : Colors.grey,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                vendor['online'] == true
                    ? AppLocalizations.translate('متصل الآن')
                    : AppLocalizations.translate('غير متصل'),
                style: const TextStyle(fontSize: 11, color: Color(0xFF777777), fontFamily: 'Poppins'),
              ),
            ],
          )
        ]),
      ]),
      actions: [
        if ((vendor['id'] ?? widget.vendorId) != 0)
          IconButton(
            tooltip: 'عرض المتجر',
            onPressed: () {
              final rawId = vendor['id'] ?? widget.vendorId;
              final storeId = rawId is num ? rawId.toInt() : (int.tryParse(rawId.toString()) ?? widget.vendorId);
              Navigator.of(context).pushNamed(
                AppRoutes.vendorStore,
                arguments: {
                  'vendorId': storeId,
                  'vendorName': vendor['name']?.toString(),
                },
              );
            },
            icon: const Icon(Icons.storefront_outlined, color: Color(0xFFE85D04)),
          ),
        IconButton(
          tooltip: 'تحديث المحادثة',
          onPressed: _controller.load,
          icon: const Icon(Icons.refresh_rounded, color: Color(0xFF111111)),
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _body(BuildContext context) {
    if (_controller.isLoading && _controller.thread == null) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFFE85D04)));
    }
    if (_controller.thread == null) {
      return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(_controller.errorMessage ?? 'تعذر تحميل المحادثة.', style: const TextStyle(fontFamily: 'Poppins')),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: _controller.load,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFE85D04),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: Text(AppLocalizations.translate("إعادة المحاولة")),
        )
      ]));
    }
    final messages = _controller.thread!.messages;
    return Directionality(
        textDirection: Directionality.of(context),
        child: Column(children: [
          Expanded(
              child: ListView.builder(
                  controller: scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (_, index) => _MessageBubble(message: messages[index]))),
          if (_controller.pickedFile != null)
            _AttachmentPreview(name: _controller.pickedFile!.name, onRemove: _controller.clearAttachment),
          if (_controller.errorMessage != null)
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child:
                    Text(_controller.errorMessage!, style: const TextStyle(color: Colors.red, fontFamily: 'Poppins'))),
          _Composer(controller: _controller)
        ]));
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});
  final ChatMessageModel message;
  @override
  Widget build(BuildContext context) {
    final isCustomer = message.isCustomer;
    return Align(
        alignment: isCustomer ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .78),
            decoration: BoxDecoration(
                color: isCustomer ? const Color(0xFFE85D04) : Colors.white,
                borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(16),
                    topRight: const Radius.circular(16),
                    bottomLeft: Radius.circular(isCustomer ? 16 : 4),
                    bottomRight: Radius.circular(isCustomer ? 4 : 16)),
                border: isCustomer ? null : Border.all(color: const Color(0xFFE5E7EB)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.03),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  )
                ]),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (message.hasAttachment)
                Row(children: [
                  Icon(message.messageType == 'image' ? Icons.image_outlined : Icons.attach_file,
                      size: 17, color: isCustomer ? Colors.white : const Color(0xFFE85D04)),
                  const SizedBox(width: 6),
                  Flexible(
                      child: Text(message.attachmentName ?? 'مرفق',
                          style: TextStyle(
                              color: isCustomer ? Colors.white : const Color(0xFF111111),
                              fontWeight: FontWeight.w600,
                              fontFamily: 'Poppins')))
                ]),
              if (message.body?.isNotEmpty == true) ...[
                if (message.hasAttachment) const SizedBox(height: 6),
                Text(message.body!,
                    style: TextStyle(
                        color: isCustomer ? Colors.white : const Color(0xFF111111),
                        height: 1.45,
                        fontFamily: 'Poppins')),
              ],
              const SizedBox(height: 5),
              Row(mainAxisSize: MainAxisSize.min, children: [
                Text(_time(message.sentAt),
                    style: TextStyle(
                        fontSize: 10,
                        color: isCustomer ? Colors.white70 : const Color(0xFF777777),
                        fontFamily: 'Poppins')),
                if (isCustomer) ...[
                  const SizedBox(width: 5),
                  Icon(message.isRead ? Icons.done_all : Icons.done,
                      size: 14, color: message.isRead ? Colors.white : Colors.white70)
                ]
              ])
            ])));
  }
}

class _Composer extends StatelessWidget {
  const _Composer({required this.controller});
  final ChatController controller;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
          color: Colors.white,
          border: const Border(top: BorderSide(color: Color(0xFFE5E7EB))),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, -2))]),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            IconButton(
                onPressed: controller.isSending ? null : controller.pickAttachment,
                icon: const Icon(Icons.attach_file_rounded, color: Color(0xFFE85D04))),
            Expanded(
                child: TextField(
                    controller: controller.messageController,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.newline,
                    style: const TextStyle(fontFamily: 'Poppins', fontSize: 14, color: Color(0xFF111111)),
                    decoration: InputDecoration(
                        hintText: AppLocalizations.translate("اكتب رسالتك..."),
                        hintStyle: const TextStyle(color: Color(0xFF777777), fontFamily: 'Poppins', fontSize: 13),
                        filled: true,
                        fillColor: const Color(0xFFF8F9FA),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: const BorderSide(color: Color(0xFFE85D04), width: 1.5),
                        )))),
            const SizedBox(width: 8),
            IconButton(
                onPressed: controller.isSending ? null : controller.send,
                icon: Container(
                    width: 42,
                    height: 42,
                    decoration: const BoxDecoration(
                      color: Color(0xFFE85D04),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.send_rounded, color: Colors.white, size: 18))),
          ],
        ),
      ),
    );
  }
}

class _AttachmentPreview extends StatelessWidget {
  const _AttachmentPreview({required this.name, required this.onRemove});
  final String name;
  final VoidCallback onRemove;
  @override
  Widget build(BuildContext context) => Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
          color: const Color(0xFFE85D04).withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE85D04).withOpacity(0.2))),
      child: Row(children: [
        const Icon(Icons.attach_file, size: 18, color: Color(0xFFE85D04)),
        const SizedBox(width: 8),
        Expanded(
            child: Text(name,
                overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Poppins', fontSize: 13))),
        IconButton(
          onPressed: onRemove,
          icon: const Icon(Icons.close_rounded, size: 18, color: Color(0xFF777777)),
          constraints: const BoxConstraints(),
          padding: EdgeInsets.zero,
        )
      ]));
}

String _time(DateTime? date) =>
    date == null ? '' : '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
