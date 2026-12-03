class ChatbotMessageModel {
  const ChatbotMessageModel({required this.id, required this.sender, required this.body, required this.messageType, required this.referenceType, required this.referenceId, required this.createdAt, this.intent, this.confidence, this.handoff = false, this.cards = const []});

  final int id;
  final String sender;
  final String body;
  final String messageType;
  final String? referenceType;
  final int? referenceId;
  final DateTime? createdAt;
  final String? intent;
  final double? confidence;
  final bool handoff;
  final List<ChatbotCardModel> cards;

  bool get isCustomer => sender == 'customer';

  factory ChatbotMessageModel.fromJson(Map<String, dynamic> json) => ChatbotMessageModel(
        id: _asInt(json['id']),
        sender: json['sender']?.toString() ?? 'bot',
        body: json['body']?.toString() ?? '',
        messageType: json['message_type']?.toString() ?? 'text',
        referenceType: json['reference_type']?.toString(),
        referenceId: json['reference_id'] == null ? null : _asInt(json['reference_id']),
        createdAt: json['created_at'] == null ? null : DateTime.tryParse(json['created_at'].toString()),
        intent: json['intent']?.toString(),
        confidence: json['confidence'] == null ? null : _asDouble(json['confidence']),
        handoff: json['handoff'] == true,
        cards: json['cards'] is List ? (json['cards'] as List).whereType<Map>().map((item) => ChatbotCardModel.fromJson(Map<String, dynamic>.from(item))).toList() : const [],
      );
}

class ChatbotCardModel {
  const ChatbotCardModel({required this.id, required this.type, required this.name, required this.price, required this.currency, required this.imageUrl, required this.vendorName, this.answer});

  final int id;
  final String type;
  final String name;
  final double price;
  final String currency;
  final String? imageUrl;
  final String? vendorName;
  final String? answer;

  factory ChatbotCardModel.fromJson(Map<String, dynamic> json) => ChatbotCardModel(
        id: _asInt(json['id']),
        type: json['type']?.toString() ?? 'product',
        name: json['name']?.toString() ?? '',
        price: _asDouble(json['price']),
        currency: json['currency']?.toString() ?? 'SAR',
        imageUrl: json['image_url']?.toString(),
        vendorName: json['vendor_name']?.toString(),
        answer: json['answer']?.toString(),
      );
}

int _asInt(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

double _asDouble(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}
