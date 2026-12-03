import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../models/chatbot_model.dart';

class ChatbotReply {
  const ChatbotReply({
    required this.conversationId,
    required this.userMessage,
    required this.botMessage,
    required this.reply,
    required this.cards,
    required this.cardType,
    required this.intent,
    required this.confidence,
    required this.handoff,
  });

  final int conversationId;
  final ChatbotMessageModel userMessage;
  final ChatbotMessageModel botMessage;
  final String reply;
  final List<ChatbotCardModel> cards;
  final String cardType;
  final String intent;
  final double confidence;
  final bool handoff;
}

class ChatbotHistory {
  const ChatbotHistory({required this.conversationId, required this.messages});
  final int? conversationId;
  final List<ChatbotMessageModel> messages;
}

class ChatbotService {
  ChatbotService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<ChatbotHistory> fetchHistory() async {
    final payload = await _apiClient.get('${AppConstants.customerChatbotPath}/history');
    final data = payload['data'];
    if (data is! Map) throw const ApiException(message: 'استجابة سجل المساعد الذكي غير صالحة.');
    final json = Map<String, dynamic>.from(data);
    final raw = json['messages'];
    return ChatbotHistory(
      conversationId: json['conversation_id'] == null ? null : _asInt(json['conversation_id']),
      messages: raw is List
          ? raw.whereType<Map>().map((item) => ChatbotMessageModel.fromJson(Map<String, dynamic>.from(item))).toList()
          : const [],
    );
  }

  Future<ChatbotReply> send(String message) async {
    final payload = await _apiClient.post(AppConstants.customerChatbotPath, body: {'message': message.trim()});
    final data = payload['data'];
    if (data is! Map) throw const ApiException(message: 'استجابة المساعد الذكي غير صالحة.');
    final json = Map<String, dynamic>.from(data);
    if (json['user_message'] is! Map || json['bot_message'] is! Map) {
      throw const ApiException(message: 'لم يرجع المساعد الذكي بيانات رسالة مكتملة.');
    }
    final rawCards = json['cards'];
    final botMessage = ChatbotMessageModel.fromJson(Map<String, dynamic>.from(json['bot_message'] as Map));
    if (botMessage.body.trim().isEmpty) {
      throw const ApiException(message: 'لم يرجع المساعد الذكي ردًا صالحًا. يرجى المحاولة مرة أخرى.');
    }
    return ChatbotReply(
      conversationId: _asInt(json['conversation_id']),
      userMessage: ChatbotMessageModel.fromJson(Map<String, dynamic>.from(json['user_message'] as Map)),
      botMessage: botMessage,
      reply: json['reply']?.toString() ?? botMessage.body,
      cards: rawCards is List
          ? rawCards.whereType<Map>().map((item) => ChatbotCardModel.fromJson(Map<String, dynamic>.from(item))).toList()
          : const [],
      cardType: json['card_type']?.toString() ?? 'text',
      intent: json['intent']?.toString() ?? 'general',
      confidence: _asDouble(json['confidence']),
      handoff: json['handoff'] == true,
    );
  }
}

double _asDouble(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

int _asInt(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}
