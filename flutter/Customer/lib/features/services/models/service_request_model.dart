import 'service_model.dart';

class ServiceRequestStatusStep {
  const ServiceRequestStatusStep({required this.key, required this.label, required this.completed, required this.current});

  final String key;
  final String label;
  final bool completed;
  final bool current;

  factory ServiceRequestStatusStep.fromJson(Map<String, dynamic> json) {
    return ServiceRequestStatusStep(
      key: json['key']?.toString() ?? 'pending',
      label: json['label']?.toString() ?? 'قيد المراجعة',
      completed: json['completed'] == true,
      current: json['current'] == true,
    );
  }
}

class ServiceRequestModel {
  const ServiceRequestModel({
    required this.id,
    required this.requestNumber,
    required this.status,
    required this.statusLabel,
    required this.statusSteps,
    required this.isCancelled,
    required this.receivedConfirmation,
    required this.requestDetails,
    required this.requestDate,
    required this.scheduledDate,
    required this.scheduledTime,
    required this.completedDate,
    required this.estimatedDurationMinutes,
    required this.estimatedArrivalMinutes,
    required this.technician,
    required this.customer,
    required this.service,
    required this.vendor,
  });

  final int id;
  final String requestNumber;
  final String status;
  final String statusLabel;
  final List<ServiceRequestStatusStep> statusSteps;
  final bool isCancelled;
  final bool receivedConfirmation;
  final String requestDetails;
  final DateTime? requestDate;
  final DateTime? scheduledDate;
  final String? scheduledTime;
  final DateTime? completedDate;
  final int? estimatedDurationMinutes;
  final int? estimatedArrivalMinutes;
  final Map<String, dynamic> technician;
  final Map<String, dynamic> customer;
  final ServiceModel? service;
  final Map<String, dynamic> vendor;

  String get vendorName => vendor['name']?.toString() ?? service?.vendorName ?? '—';
  String get technicianName => technician['name']?.toString() ?? '';
  bool get canConfirmReceipt => status == 'completed' && !receivedConfirmation;

  factory ServiceRequestModel.fromJson(Map<String, dynamic> json) {
    final rawSteps = json['status_steps'];
    return ServiceRequestModel(
      id: _asInt(json['id']),
      requestNumber: json['request_number']?.toString() ?? '',
      status: json['request_status']?.toString() ?? 'pending',
      statusLabel: json['status_label']?.toString() ?? 'قيد المراجعة',
      statusSteps: rawSteps is List
          ? rawSteps.whereType<Map>().map((step) => ServiceRequestStatusStep.fromJson(Map<String, dynamic>.from(step))).toList()
          : const [],
      isCancelled: json['is_cancelled'] == true,
      receivedConfirmation: json['received_confirmation'] == true,
      requestDetails: json['request_details']?.toString() ?? '',
      requestDate: _asDate(json['request_date']),
      scheduledDate: _asDate(json['scheduled_date']),
      scheduledTime: json['scheduled_time']?.toString(),
      completedDate: _asDate(json['completed_date']),
      estimatedDurationMinutes: json['estimated_duration_minutes'] == null ? null : _asInt(json['estimated_duration_minutes']),
      estimatedArrivalMinutes: json['estimated_arrival_minutes'] == null ? null : _asInt(json['estimated_arrival_minutes']),
      technician: json['technician'] is Map ? Map<String, dynamic>.from(json['technician'] as Map) : const {},
      customer: json['customer'] is Map ? Map<String, dynamic>.from(json['customer'] as Map) : const {},
      service: json['service'] is Map ? ServiceModel.fromJson(Map<String, dynamic>.from(json['service'] as Map)) : null,
      vendor: json['vendor'] is Map ? Map<String, dynamic>.from(json['vendor'] as Map) : const {},
    );
  }

  ServiceRequestModel withStatus({required String nextStatus, required String nextLabel, bool? confirmation, DateTime? updatedAt}) {
    final order = ['pending', 'accepted', 'in_progress', 'awaiting_confirmation', 'completed'];
    final currentIndex = order.indexOf(nextStatus);
    final steps = statusSteps.map((step) {
      final stepIndex = order.indexOf(step.key);
      return ServiceRequestStatusStep(
        key: step.key,
        label: step.label,
        completed: currentIndex >= 0 && stepIndex <= currentIndex,
        current: step.key == nextStatus,
      );
    }).toList();
    return ServiceRequestModel(
      id: id,
      requestNumber: requestNumber,
      status: nextStatus,
      statusLabel: nextLabel,
      statusSteps: steps,
      isCancelled: nextStatus == 'cancelled',
      receivedConfirmation: confirmation ?? receivedConfirmation,
      requestDetails: requestDetails,
      requestDate: requestDate,
      scheduledDate: scheduledDate,
      scheduledTime: scheduledTime,
      completedDate: completedDate,
      estimatedDurationMinutes: estimatedDurationMinutes,
      estimatedArrivalMinutes: estimatedArrivalMinutes,
      technician: technician,
      customer: customer,
      service: service,
      vendor: vendor,
    );
  }
}

int _asInt(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

DateTime? _asDate(dynamic value) => value == null ? null : DateTime.tryParse(value.toString());
