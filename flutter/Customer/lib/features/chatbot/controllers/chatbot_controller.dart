import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../models/chatbot_model.dart';
import '../services/chatbot_service.dart';

enum ChatbotStatus { initial, loading, ready, sending, error }

class ChatbotController extends ChangeNotifier {
  ChatbotController({ChatbotService? service}) : _service = service ?? ChatbotService();

  final ChatbotService _service;
  ChatbotStatus status = ChatbotStatus.initial;
  List<ChatbotMessageModel> messages = [];
  List<ChatbotCardModel> cards = [];
  String? cardType;
  String? intent;
  double confidence = 0;
  bool handoff = false;
  String? errorMessage;
  String? lastFailedMessage;
  final messageController = TextEditingController();

  bool get isLoading => status == ChatbotStatus.loading;
  bool get isSending => status == ChatbotStatus.sending;

  Future<void> load() async {
    status = ChatbotStatus.loading;
    errorMessage = null;
    notifyListeners();
    try {
      final history = await _service.fetchHistory();
      messages = history.messages;
      for (final item in messages.reversed) {
        if (item.cards.isNotEmpty) {
          cards = item.cards;
          cardType = item.messageType;
          intent = item.intent;
          confidence = item.confidence ?? 0;
          handoff = item.handoff;
          break;
        }
      }
      status = ChatbotStatus.ready;
    } on ApiException catch (error) {
      status = ChatbotStatus.error;
      errorMessage = error.message;
    } catch (_) {
      status = ChatbotStatus.error;
      errorMessage = 'تعذر تحميل مساعد AurexSafe.';
    }
    notifyListeners();
  }

  Future<void> send([String? text]) async {
    final value = (text ?? messageController.text).trim();
    if (value.isEmpty || isSending) return;
    status = ChatbotStatus.sending;
    errorMessage = null;
    lastFailedMessage = null;
    notifyListeners();
    try {
      final response = await _service.send(value);
      messages = [...messages, response.userMessage, response.botMessage];
      cards = response.cards;
      cardType = response.cardType;
      intent = response.intent;
      confidence = response.confidence;
      handoff = response.handoff;
      if (text == null) messageController.clear();
      status = ChatbotStatus.ready;
    } on ApiException catch (error) {
      status = ChatbotStatus.ready;
      errorMessage = error.message;
      lastFailedMessage = value;
    } catch (_) {
      status = ChatbotStatus.ready;
      errorMessage = 'تعذر إرسال الرسالة إلى المساعد الذكي.';
      lastFailedMessage = value;
    }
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

  @override
  void dispose() {
    messageController.dispose();
    super.dispose();
  }
}
