import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/app_async_state.dart';
import '../../core/widgets/vendor_ui_kit.dart';

// Screen 20: Vendor AI Business Copilot & Support Complaints
class VendorChatbotScreen extends StatefulWidget {
  const VendorChatbotScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<VendorChatbotScreen> createState() => _VendorChatbotScreenState();
}

class _VendorChatbotScreenState extends State<VendorChatbotScreen> {
  final ApiClient _api = ApiClient();
  final TextEditingController _inputCtrl = TextEditingController();
  bool _loading = true;
  bool _sending = false;
  int _mode = 0; // 0 = AI Copilot, 1 = Support & Complaints

  List<Map<String, dynamic>> _messages = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _complaints = <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _list(dynamic v) =>
      v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];
  Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await Future.wait([
        _api.get(AppConstants.vendorChatbotHistoryPath),
        _api.get(AppConstants.vendorComplaintsPath),
      ]);
      if (mounted) {
        setState(() {
          _messages = _list(_map(res[0]['data'])['messages'].runtimeType == List ? _map(res[0]['data'])['messages'] : res[0]['data']);
          _complaints = _list(res[1]['data']);
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _ask(String prompt) async {
    if (prompt.trim().isEmpty || _sending) return;
    _inputCtrl.clear();
    setState(() {
      _sending = true;
      _messages.add({'sender': 'vendor', 'body': prompt.trim()});
    });
    try {
      final res = await _api.post(AppConstants.vendorChatbotPath, body: {'message': prompt.trim()});
      final data = _map(res['data']);
      final reply = data['reply']?.toString() ?? res['reply']?.toString() ?? 'تم استلام استفسارك.';
      if (mounted) {
        setState(() {
          _messages.add({'sender': 'bot', 'body': reply});
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _messages.add({'sender': 'bot', 'body': e.detailedMessage});
        });
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  static const _quickPrompts = <String>[
    'أعطني ملخص المتجر والرصيد وتنبيهات المخزون',
    'أين حالة الطلبات الحالية؟',
    'ما المنتجات المتوفرة وأسعارها؟',
    'أحتاج التحدث مع فريق دعم التجار',
  ];

  @override
  Widget build(BuildContext context) {
    if (_loading) return const AppLoadingState(message: 'جارٍ تهيئة المساعد الذكي للأعمال...');

    final body = Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              ChoiceChip(
                selected: _mode == 0,
                onSelected: (_) => setState(() => _mode = 0),
                avatar: const Icon(Icons.auto_awesome_rounded, size: 17),
                label: const Text('المساعد الذكي للأعمال (AI)'),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                selected: _mode == 1,
                onSelected: (_) => setState(() => _mode = 1),
                avatar: const Icon(Icons.support_agent_rounded, size: 17),
                label: Text('الشكاوى والنزاعات (${_complaints.length})'),
              ),
            ],
          ),
        ),
        Expanded(child: _mode == 0 ? _buildAiCopilot() : _buildComplaints()),
      ],
    );

    return widget.embedded
        ? body
        : Scaffold(appBar: AppBar(title: const Text('المساعد الذكي ودعم التجار')), body: body);
  }

  Widget _buildAiCopilot() {
    return Column(
      children: [
        SizedBox(
          height: 40,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: _quickPrompts.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, idx) => ActionChip(
              onPressed: () => _ask(_quickPrompts[idx]),
              label: Text(_quickPrompts[idx], style: const TextStyle(fontSize: 12)),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _messages.isEmpty
              ? const AppEmptyState(
                  icon: Icons.psychology_outlined,
                  message: 'مرحبًا بك في مساعد التاجر الذكي في AurexSafe',
                  subtitle: 'اسألني عن رصيد المحفظة، الأصناف منخفضة المخزون، طلبات عروض الأسعار (RFQ)، أو حالة الطلبات.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _messages.length,
                  itemBuilder: (_, idx) {
                    final m = _messages[idx];
                    final isVendor = m['sender'] == 'vendor' || m['sender_type'] == 'vendor';
                    return Align(
                      alignment: isVendor ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 540),
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isVendor ? const Color(AppColors.deepIndigo) : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: isVendor ? null : Border.all(color: const Color(AppColors.hairlineBorder)),
                        ),
                        child: Text(
                          m['body']?.toString() ?? m['message']?.toString() ?? '',
                          style: TextStyle(
                            color: isVendor ? Colors.white : const Color(AppColors.textPrimary),
                            height: 1.5,
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _inputCtrl,
                  onSubmitted: _ask,
                  decoration: const InputDecoration(hintText: 'اسأل المساعد الذكي عن مبيعاتك أو مخزونك...'),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _sending ? null : () => _ask(_inputCtrl.text),
                child: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.send_rounded),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildComplaints() {
    if (_complaints.isEmpty) {
      return const AppEmptyState(
        icon: Icons.verified_user_outlined,
        message: 'سجل متجرك خالٍ من الشكاوى والنزاعات المفتوحة.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _complaints.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        final c = _complaints[idx];
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(AppColors.hairlineBorder)),
          ),
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(c['subject']?.toString() ?? 'بلاغ دعم', style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(c['description']?.toString() ?? ''),
            trailing: VendorStatusBadge(status: c['status']?.toString() ?? 'pending'),
          ),
        );
      },
    );
  }
}
