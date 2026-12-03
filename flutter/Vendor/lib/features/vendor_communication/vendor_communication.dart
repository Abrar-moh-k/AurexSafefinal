import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/app_async_state.dart';
import '../../core/widgets/vendor_ui_kit.dart';

// Screen 19: Customer Live Chat & Notifications Center
class VendorCommunicationScreen extends StatefulWidget {
  const VendorCommunicationScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<VendorCommunicationScreen> createState() => _VendorCommunicationScreenState();
}

class _VendorCommunicationScreenState extends State<VendorCommunicationScreen> {
  final ApiClient _api = ApiClient();
  bool _loading = true;
  int _section = 0; // 0 = Chat Threads, 1 = Notifications

  List<Map<String, dynamic>> _threads = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _notifications = <Map<String, dynamic>>[];
  Map<String, dynamic>? _activeThread;
  List<Map<String, dynamic>> _messages = <Map<String, dynamic>>[];
  final _msgCtrl = TextEditingController();
  Timer? _pollTimer;
  int _lastMessageId = 0;

  /// The open thread is refreshed periodically so a customer reply does not
  /// require leaving and re-entering the screen. Cancelled in [dispose].
  static const _pollInterval = Duration(seconds: 15);

  @override
  void initState() {
    super.initState();
    _load();
    _pollTimer = Timer.periodic(_pollInterval, (_) => _pollActiveThread());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _pollActiveThread() async {
    final active = _activeThread;
    if (!mounted || active == null) return;
    try {
      final id = (active['id'] as num).toInt();
      final res = await _api.get('${AppConstants.vendorChatPath}/$id');
      final messages = _list(_map(res['data'])['messages']);
      final newest = messages.isEmpty ? 0 : (messages.last['id'] as num?)?.toInt() ?? 0;
      if (!mounted || newest == _lastMessageId) return;
      setState(() {
        _messages = messages;
        _lastMessageId = newest;
      });
    } catch (_) {
      // polling is best-effort; the manual refresh button stays available
    }
  }

  List<Map<String, dynamic>> _list(dynamic v) =>
      v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];
  Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await Future.wait([
        _api.get(AppConstants.vendorChatPath),
        _api.get(AppConstants.vendorNotificationsPath),
      ]);
      if (mounted) {
        setState(() {
          _threads = _list(res[0]['data']);
          _notifications = _list(res[1]['data']);
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openThread(Map<String, dynamic> thread) async {
    final id = (thread['id'] as num).toInt();
    final res = await _api.get('${AppConstants.vendorChatPath}/$id');
    final data = _map(res['data']);
    final messages = _list(data['messages']);
    if (mounted) {
      setState(() {
        _activeThread = thread;
        _messages = messages;
        _lastMessageId = messages.isEmpty ? 0 : (messages.last['id'] as num?)?.toInt() ?? 0;
      });
    }
  }

  Future<void> _sendMessage() async {
    if (_activeThread == null || _msgCtrl.text.trim().isEmpty) return;
    final id = (_activeThread!['id'] as num).toInt();
    final text = _msgCtrl.text.trim();
    _msgCtrl.clear();
    // Laravel validates `body` (see Api\Vendor\ChatController::storeMessage);
    // sending `message` returned 422 and silently dropped the reply.
    await _api.post('${AppConstants.vendorChatPath}/$id/messages', body: {'body': text});
    await _openThread(_activeThread!);
  }

  Future<void> _markAllRead() async {
    await _api.put('${AppConstants.vendorNotificationsPath}/read-all');
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const AppLoadingState(message: 'جارٍ تحميل محادثات العملاء والإشعارات...');

    final body = Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              ChoiceChip(
                selected: _section == 0,
                onSelected: (_) => setState(() => _section = 0),
                avatar: const Icon(Icons.forum_outlined, size: 17),
                label: Text('محادثات العملاء (${_threads.length})'),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                selected: _section == 1,
                onSelected: (_) => setState(() => _section = 1),
                avatar: const Icon(Icons.notifications_none_rounded, size: 17),
                label: Text('الإشعارات (${_notifications.length})'),
              ),
              const Spacer(),
              if (_section == 1 && _notifications.isNotEmpty)
                TextButton(onPressed: _markAllRead, child: const Text('تحديد الكل كمقروء')),
              IconButton(
                tooltip: 'تحديث المحادثات والإشعارات',
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded, size: 20),
              ),
            ],
          ),
        ),
        Expanded(
          child: _section == 0 ? _buildChatSection() : _buildNotificationsSection(),
        ),
      ],
    );

    return widget.embedded
        ? body
        : Scaffold(appBar: AppBar(title: const Text('مركز التواصل والإشعارات')), body: body);
  }

  Widget _buildChatSection() {
    if (_activeThread != null) {
      return Column(
        children: [
          ListTile(
            leading: IconButton(
              onPressed: () => setState(() => _activeThread = null),
              icon: const Icon(Icons.arrow_forward_rounded),
            ),
            title: Text(
              _map(_activeThread!['customer'])['name']?.toString() ?? 'محادثة عميل',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(_activeThread!['subject']?.toString() ?? ''),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (_, idx) {
                final m = _messages[idx];
                final isVendor = m['sender_type'] == 'vendor' || m['is_mine'] == true;
                return Align(
                  alignment: isVendor ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: isVendor ? const Color(AppColors.electricViolet) : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: isVendor ? null : Border.all(color: const Color(AppColors.hairlineBorder)),
                    ),
                    child: Text(
                      m['message']?.toString() ?? m['body']?.toString() ?? '',
                      style: TextStyle(color: isVendor ? Colors.white : const Color(AppColors.textPrimary)),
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
                    controller: _msgCtrl,
                    onSubmitted: (_) => _sendMessage(),
                    decoration: const InputDecoration(hintText: 'اكتب ردًا احترافيًا للعميل...'),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(onPressed: _sendMessage, child: const Icon(Icons.send_rounded)),
              ],
            ),
          ),
        ],
      );
    }

    if (_threads.isEmpty) {
      return const AppEmptyState(
        icon: Icons.chat_bubble_outline_rounded,
        message: 'لا توجد محادثات نشطة مع العملاء حاليًا.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _threads.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        final t = _threads[idx];
        final customer = _map(t['customer']);
        return Card(
          child: ListTile(
            onTap: () => _openThread(t),
            leading: const CircleAvatar(
              backgroundColor: Color(AppColors.softLavender),
              child: Icon(Icons.person_outline_rounded, color: Color(AppColors.electricViolet)),
            ),
            title: Text(customer['name']?.toString() ?? 'عميل المنصة', style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(t['last_message']?.toString() ?? t['subject']?.toString() ?? ''),
            trailing: const Icon(Icons.chevron_left_rounded),
          ),
        );
      },
    );
  }

  Widget _buildNotificationsSection() {
    if (_notifications.isEmpty) {
      return const AppEmptyState(
        icon: Icons.notifications_off_outlined,
        message: 'لا توجد إشعارات جديدة حاليًا.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _notifications.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        final n = _notifications[idx];
        final unread = n['read_at'] == null;
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: unread ? const Color(AppColors.softLavender).withOpacity(0.35) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(AppColors.hairlineBorder)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                unread ? Icons.notifications_active_rounded : Icons.notifications_none_rounded,
                color: const Color(AppColors.electricViolet),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(n['title']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text(n['body']?.toString() ?? '', style: const TextStyle(fontSize: 12.5)),
                  ],
                ),
              ),
              VendorStatusBadge(status: n['type']?.toString() ?? 'info'),
            ],
          ),
        );
      },
    );
  }
}
