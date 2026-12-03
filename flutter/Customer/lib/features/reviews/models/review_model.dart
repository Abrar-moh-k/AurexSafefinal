class ReviewModel {
  const ReviewModel({required this.id, required this.customerName, required this.rating, required this.title, required this.body, required this.status, required this.reviewableType, required this.reviewableId, this.createdAt});
  final int id; final String customerName; final int rating; final String? title; final String? body; final String status; final String reviewableType; final int reviewableId; final DateTime? createdAt;
  factory ReviewModel.fromJson(Map<String, dynamic> json) { final customer = json['customer'] is Map ? Map<String, dynamic>.from(json['customer'] as Map) : <String, dynamic>{}; return ReviewModel(id: _int(json['id']), customerName: customer['name']?.toString() ?? 'عميل AurexSafe', rating: _int(json['rating']), title: json['title']?.toString(), body: json['body']?.toString(), status: json['status']?.toString() ?? 'approved', reviewableType: json['reviewable_type']?.toString() ?? '', reviewableId: _int(json['reviewable_id']), createdAt: json['created_at'] == null ? null : DateTime.tryParse(json['created_at'].toString())); }
}
int _int(dynamic value) => value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? 0;
