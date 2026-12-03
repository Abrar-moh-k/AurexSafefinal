class NotificationModel {
  const NotificationModel({required this.id, required this.title, required this.body, required this.type, required this.isRead, required this.createdAt, required this.referenceType, required this.referenceId});

  final int id;
  final String title;
  final String body;
  final String type;
  final bool isRead;
  final DateTime? createdAt;
  final String? referenceType;
  final int? referenceId;

  NotificationModel markRead() => NotificationModel(id: id, title: title, body: body, type: type, isRead: true, createdAt: createdAt, referenceType: referenceType, referenceId: referenceId);

  factory NotificationModel.fromJson(Map<String, dynamic> json) => NotificationModel(
        id: _asInt(json['id']),
        title: json['title']?.toString() ?? '',
        body: json['body']?.toString() ?? '',
        type: json['type']?.toString() ?? 'system',
        isRead: json['is_read'] == true,
        createdAt: json['created_at'] == null ? null : DateTime.tryParse(json['created_at'].toString()),
        referenceType: json['reference_type']?.toString(),
        referenceId: json['reference_id'] == null ? null : _asInt(json['reference_id']),
      );
}

int _asInt(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}
