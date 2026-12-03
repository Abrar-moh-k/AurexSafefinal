import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../models/chat_model.dart';
import '../services/chat_service.dart';

enum ChatStatus { initial, loading, ready, sending, error }

class ChatController extends ChangeNotifier {
  ChatController({required this.vendorId, this.threadId, this.orderId, this.serviceRequestId, ChatService? service}) : _service = service ?? ChatService();

  final int vendorId;
  final int? threadId;
  final int? orderId;
  final int? serviceRequestId;
  final ChatService _service;

  ChatStatus status = ChatStatus.initial;
  ChatThreadModel? thread;
  PlatformFile? pickedFile;
  String? errorMessage;
  final messageController = TextEditingController();

  bool get isLoading => status == ChatStatus.loading;
  bool get isSending => status == ChatStatus.sending;

  Future<void> load() async {
    status = ChatStatus.loading;
    errorMessage = null;
    notifyListeners();
    try {
      thread = threadId == null ? await _service.openThread(vendorId: vendorId, orderId: orderId, serviceRequestId: serviceRequestId) : await _service.fetchThread(threadId!);
      status = ChatStatus.ready;
    } on ApiException catch (error) {
      status = ChatStatus.error;
      errorMessage = error.message;
    } catch (_) {
      status = ChatStatus.error;
      errorMessage = 'تعذر تحميل المحادثة.';
    }
    notifyListeners();
  }

  /// Silent re-fetch used by [ChatScreen] polling: it never flips the screen into
  /// its loading/error state, so a dropped poll cannot clear the conversation.
  Future<void> refreshThread() async {
    final current = thread;
    if (current == null || isSending) return;
    try {
      thread = await _service.fetchThread(current.id);
      notifyListeners();
    } on ApiException {
      // keep the last good conversation on a transient failure
    } catch (_) {
      // same as above: polling is best-effort
    }
  }

  Future<void> pickAttachment() async {
    final result = await FilePicker.platform.pickFiles(withData: false, type: FileType.custom, allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'pdf', 'mp4', 'mov']);
    if (result != null && result.files.single.path != null) {
      pickedFile = result.files.single;
      notifyListeners();
    }
  }

  void clearAttachment() {
    pickedFile = null;
    notifyListeners();
  }

  Future<void> send() async {
    if (thread == null || isSending) return;
    if (messageController.text.trim().isEmpty && pickedFile == null) return;
    status = ChatStatus.sending;
    errorMessage = null;
    notifyListeners();
    try {
      UploadedAttachment? attachment;
      var type = 'text';
      if (pickedFile?.path != null) {
        attachment = await _service.upload(pickedFile!.path!);
        type = attachment.mimeType.startsWith('image/') ? 'image' : 'file';
      }
      final message = await _service.sendMessage(threadId: thread!.id, body: messageController.text, messageType: type, attachment: attachment);
      thread = ChatThreadModel(id: thread!.id, vendor: thread!.vendor, orderId: thread!.orderId, serviceRequestId: thread!.serviceRequestId, unreadCount: 0, messages: [...thread!.messages, message]);
      messageController.clear();
      pickedFile = null;
      status = ChatStatus.ready;
    } on ApiException catch (error) {
      status = ChatStatus.ready;
      errorMessage = error.message;
    } catch (_) {
      status = ChatStatus.ready;
      errorMessage = 'تعذر إرسال الرسالة.';
    }
    notifyListeners();
  }

  @override
  void dispose() {
    messageController.dispose();
    super.dispose();
  }
}
