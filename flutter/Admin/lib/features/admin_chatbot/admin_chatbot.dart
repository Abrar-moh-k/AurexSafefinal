import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/token_storage.dart';

class AdminChatbotMessage {
  const AdminChatbotMessage({
    required this.id,
    required this.sender,
    required this.body,
    required this.intent,
    required this.handoff,
  });

  final int id;
  final String sender;
  final String body;
  final String intent;
  final bool handoff;

  factory AdminChatbotMessage.fromJson(Map<String, dynamic> json) => AdminChatbotMessage(
        id: json['id'] is num ? (json['id'] as num).toInt() : 0,
        sender: json['sender']?.toString() ?? 'bot',
        body: json['body']?.toString() ?? '',
        intent: json['intent']?.toString() ?? 'general',
        handoff: json['handoff'] == true,
      );
}

class AdminChatbotService {
  AdminChatbotService({ApiClient? apiClient})
      : _api = apiClient ?? ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));

  final ApiClient _api;

  Future<List<AdminChatbotMessage>> history() async {
    final payload = await _api.get('/admin/chatbot/history');
    final data = payload['data'] is Map ? Map<String, dynamic>.from(payload['data'] as Map) : const <String, dynamic>{};
    final list = data['messages'] is List ? data['messages'] as List : const [];
    return list.whereType<Map>().map((e) => AdminChatbotMessage.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<List<AdminChatbotMessage>> send(String message) async {
    final payload = await _api.post('/admin/chatbot', body: {'message': message});
    final data = payload['data'] is Map ? Map<String, dynamic>.from(payload['data'] as Map) : const <String, dynamic>{};
    if (data['user_message'] is! Map || data['bot_message'] is! Map) {
      throw const ApiException(message: 'لم يرجع المساعد الذكي للإدارة بيانات رسالة مكتملة.');
    }
    final userMsg = AdminChatbotMessage.fromJson(Map<String, dynamic>.from(data['user_message'] as Map));
    final botMsg = AdminChatbotMessage.fromJson(Map<String, dynamic>.from(data['bot_message'] as Map));
    if (botMsg.body.trim().isEmpty) {
      throw const ApiException(message: 'لم يرجع المساعد الذكي للإدارة ردًا صالحًا. يرجى المحاولة مرة أخرى.');
    }
    return [userMsg, botMsg];
  }
}

class AdminChatbotController extends ChangeNotifier {
  AdminChatbotController({AdminChatbotService? service}) : _service = service ?? AdminChatbotService();

  final AdminChatbotService _service;
  List<AdminChatbotMessage> messages = const [];
  bool loading = false;
  bool sending = false;
  String? error;
  String? lastFailedMessage;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      messages = await _service.history();
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'تعذر تحميل المساعد الذكي للإدارة.';
    }
    loading = false;
    notifyListeners();
  }

  Future<void> send(String text) async {
    final clean = text.trim();
    if (clean.isEmpty || sending) return;
    sending = true;
    error = null;
    lastFailedMessage = null;
    notifyListeners();
    try {
      final reply = await _service.send(clean);
      messages = [...messages, ...reply];
    } on ApiException catch (e) {
      error = e.message;
      lastFailedMessage = clean;
    } catch (_) {
      error = 'تعذر إرسال الرسالة إلى المساعد الذكي.';
      lastFailedMessage = clean;
    }
    sending = false;
    notifyListeners();
  }

  Future<void> retryLast() async {
    final pending = lastFailedMessage;
    if (pending != null && pending.trim().isNotEmpty) {
      await send(pending);
      return;
    }
    await load();
  }
}

class AdminChatbotScreen extends StatefulWidget {
  const AdminChatbotScreen({super.key});
  @override
  State<AdminChatbotScreen> createState() => _AdminChatbotScreenState();
}

class _AdminChatbotScreenState extends State<AdminChatbotScreen> {
  // Enterprise Control Center Palette (#3259E8 Royal Blue + #F3F5F9 Cool Slate)
  static const _royalBlue = Color(0xFF3259E8);
  static const _royalSoft = Color(0xFFDCE5FF);
  static const _slateBg = Color(0xFFF3F5F9);
  static const _inkDark = Color(0xFF1C1E26);
  static const _inkMuted = Color(0xFF646B82);
  static const _borderSoft = Color(0xFFE1E5F0);

  late final AdminChatbotController controller;
  final input = TextEditingController();
  final scrollController = ScrollController();

  static const quickPrompts = [
    'ما مؤشرات المنصة الحالية؟',
    'كم عدد التجار والعملاء؟',
    'أعرض حالة أحدث الطلبات والشكاوى',
  ];

  @override
  void initState() {
    super.initState();
    controller = AdminChatbotController();
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.load());
  }

  @override
  void dispose() {
    input.dispose();
    scrollController.dispose();
    controller.dispose();
    super.dispose();
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? input.text).trim();
    if (text.isEmpty || controller.sending) return;
    if (preset == null) input.clear();
    await controller.send(text);
    if (scrollController.hasClients) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scrollController.hasClients) {
          scrollController.animateTo(
            scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedBuilder(
      animation: controller,
      builder: (_, __) => Container(
        color: isDark ? Colors.transparent : _slateBg,
        child: Column(
          children: [
            if (controller.error != null)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(AppColors.error).withOpacity(0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(AppColors.error).withOpacity(0.25)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Color(AppColors.error), size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        controller.error!,
                        style: const TextStyle(color: Color(AppColors.error), fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                    TextButton(
                      onPressed: controller.sending ? null : controller.retryLast,
                      child: const Text('إعادة المحاولة', style: TextStyle(color: _royalBlue, fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: quickPrompts
                    .map(
                      (p) => ActionChip(
                        backgroundColor: isDark ? null : Colors.white,
                        side: const BorderSide(color: _borderSoft),
                        avatar: const Icon(Icons.auto_awesome_rounded, size: 15, color: _royalBlue),
                        label: Text(
                          p,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: isDark ? Colors.white : _royalBlue,
                          ),
                        ),
                        onPressed: controller.sending ? null : () => _send(p),
                      ),
                    )
                    .toList(),
              ),
            ),
            Expanded(
              child: controller.loading
                  ? const Center(child: CircularProgressIndicator(color: _royalBlue))
                  : controller.messages.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'المساعد التحليلي للإدارة: يقرأ مؤشرات المنصة والطلبات والشكاوى دون تنفيذ تغييرات حساسة مباشرة.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: isDark ? Colors.white70 : _inkMuted, fontWeight: FontWeight.w600),
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: scrollController,
                          padding: const EdgeInsets.all(16),
                          itemCount: controller.messages.length,
                          itemBuilder: (_, i) {
                            final m = controller.messages[i];
                            final bot = m.sender == 'bot';
                            return Align(
                              alignment: bot ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
                              child: Container(
                                constraints: const BoxConstraints(maxWidth: 580),
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: bot ? (isDark ? const Color(0xFF232734) : Colors.white) : _royalBlue,
                                  borderRadius: BorderRadius.circular(18),
                                  border: bot && !isDark ? Border.all(color: _borderSoft) : null,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (bot)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: _royalSoft,
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: const Text(
                                              'المساعد التنفيذي',
                                              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11, color: _royalBlue),
                                            ),
                                          )
                                        else
                                          const Text(
                                            'الإدارة',
                                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5, color: Colors.white70),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      m.body,
                                      style: TextStyle(
                                        color: bot ? (isDark ? Colors.white : _inkDark) : Colors.white,
                                        height: 1.45,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1C1E26) : Colors.white,
                border: const Border(top: BorderSide(color: _borderSoft)),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: input,
                        enabled: !controller.sending,
                        onSubmitted: (_) => _send(),
                        decoration: InputDecoration(
                          hintText: 'اسأل عن مؤشرات المنصة أو الطلبات أو الشكاوى...',
                          filled: true,
                          fillColor: isDark ? const Color(0xFF232734) : _slateBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: const BorderSide(color: _borderSoft),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: controller.sending ? null : _send,
                      icon: controller.sending
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: _royalBlue),
                            )
                          : const CircleAvatar(
                              backgroundColor: _royalBlue,
                              child: Icon(Icons.send_rounded, color: Colors.white, size: 18),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
