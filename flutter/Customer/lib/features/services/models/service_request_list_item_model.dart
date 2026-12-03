class ServiceRequestListItemModel {
  const ServiceRequestListItemModel({required this.id, required this.requestNumber, required this.status, required this.statusLabel, required this.serviceName, required this.receivedConfirmation, this.requestDate});
  final int id;
  final String requestNumber;
  final String status;
  final String statusLabel;
  final String serviceName;
  final bool receivedConfirmation;
  final DateTime? requestDate;

  factory ServiceRequestListItemModel.fromJson(Map<String, dynamic> json) {
    final service = json['service'] is Map ? Map<String, dynamic>.from(json['service'] as Map) : <String, dynamic>{};
    return ServiceRequestListItemModel(id: _int(json['id']), requestNumber: json['request_number']?.toString() ?? '', status: json['request_status']?.toString() ?? 'pending', statusLabel: json['status_label']?.toString() ?? 'قيد المراجعة', serviceName: service['name']?.toString() ?? 'خدمة تقنية', receivedConfirmation: json['received_confirmation'] == true, requestDate: json['request_date'] == null ? null : DateTime.tryParse(json['request_date'].toString()));
  }
}

int _int(dynamic value) => value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? 0;
