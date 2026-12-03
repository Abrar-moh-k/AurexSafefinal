/// Unified typed models for all AurexSafe Delivery operational modules:
/// Notifications, Shifts, Earnings/Reports, Wallet/Payouts, Performance & Ratings,
/// Rewards, Documents, Support Tickets, Safety Incidents, and Account Approval.
library;

double _asDouble(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

bool _asBool(dynamic value) => value == true || value == 1 || value == '1';

class DeliveryNotificationItem {
  const DeliveryNotificationItem({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.isRead,
    required this.createdAt,
    this.referenceType,
    this.referenceId,
  });

  final int id;
  final String type;
  final String title;
  final String? body;
  final bool isRead;
  final DateTime? createdAt;
  final String? referenceType;
  final int? referenceId;

  factory DeliveryNotificationItem.fromJson(Map<String, dynamic> json) =>
      DeliveryNotificationItem(
        id: _asInt(json['id']),
        type: json['type']?.toString() ?? 'system',
        title: json['title']?.toString() ?? '',
        body: json['body']?.toString(),
        isRead: _asBool(json['is_read']) ||
            (json['read_at'] != null && json['read_at'].toString().isNotEmpty),
        createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
        referenceType: json['reference_type']?.toString(),
        referenceId:
            json['reference_id'] == null ? null : _asInt(json['reference_id']),
      );
}

class DeliveryNotificationPage {
  const DeliveryNotificationPage(
      {required this.items, required this.unread, required this.lastPage});

  final List<DeliveryNotificationItem> items;
  final int unread;
  final int lastPage;

  factory DeliveryNotificationPage.fromJson(Map<String, dynamic> json) {
    final raw = json['data'];
    final meta = json['meta'] is Map
        ? Map<String, dynamic>.from(json['meta'] as Map)
        : const <String, dynamic>{};
    return DeliveryNotificationPage(
      items: raw is List
          ? raw
              .whereType<Map>()
              .map((e) => DeliveryNotificationItem.fromJson(
                  Map<String, dynamic>.from(e)))
              .toList()
          : const <DeliveryNotificationItem>[],
      unread: _asInt(meta['unread']),
      lastPage: _asInt(meta['last_page'], 1),
    );
  }
}

class DeliveryShiftModel {
  const DeliveryShiftModel({
    required this.id,
    required this.status,
    required this.statusLabel,
    required this.isMine,
    this.zone,
    this.startAt,
    this.endAt,
    this.durationHours,
  });

  final int id;
  final String status;
  final String statusLabel;
  final bool isMine;
  final String? zone;
  final DateTime? startAt;
  final DateTime? endAt;
  final double? durationHours;

  bool get isAvailable => status == 'available' || status == 'open';
  bool get isBooked => status == 'booked';
  bool get isRunning => status == 'in_progress' || status == 'active';

  factory DeliveryShiftModel.fromJson(Map<String, dynamic> json) =>
      DeliveryShiftModel(
        id: _asInt(json['id']),
        status: json['status']?.toString() ?? 'available',
        statusLabel: json['status_label']?.toString() ?? 'متاحة',
        isMine: _asBool(json['is_mine']),
        zone: json['zone']?.toString(),
        startAt: DateTime.tryParse(
            (json['start_at'] ?? json['starts_at'])?.toString() ?? ''),
        endAt: DateTime.tryParse(
            (json['end_at'] ?? json['ends_at'])?.toString() ?? ''),
        durationHours: json['duration_hours'] == null
            ? null
            : _asDouble(json['duration_hours']),
      );
}

class DeliveryShiftHistory {
  const DeliveryShiftHistory({required this.items, required this.workedHours});

  final List<DeliveryShiftModel> items;
  final double workedHours;

  factory DeliveryShiftHistory.fromJson(Map<String, dynamic> json) {
    final raw = json['data'];
    final meta = json['meta'] is Map
        ? Map<String, dynamic>.from(json['meta'] as Map)
        : const <String, dynamic>{};
    return DeliveryShiftHistory(
      items: raw is List
          ? raw
              .whereType<Map>()
              .map((e) =>
                  DeliveryShiftModel.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const <DeliveryShiftModel>[],
      workedHours: _asDouble(meta['total_worked_hours']),
    );
  }
}

class EarningsSummary {
  const EarningsSummary({
    required this.pending,
    required this.paid,
    required this.today,
    required this.week,
    required this.month,
    this.year = 0,
    this.bonuses = 0,
    this.deductions = 0,
    required this.withdrawn,
    required this.cashCollected,
    required this.availableBalance,
    required this.payoutMin,
    required this.platformFeePercent,
    required this.currency,
    this.codEarningsHeld = 0,
    this.pendingPaymentEarnings = 0,
    this.reconciliationRequired = false,
    this.campaignRewardsWithdrawable,
  });

  final double pending;
  final double paid;
  final double today;
  final double week;
  final double month;
  final double year;
  final double bonuses;
  final double deductions;
  final double withdrawn;
  final double? cashCollected;
  final double availableBalance;
  final double payoutMin;
  final double platformFeePercent;
  final String currency;
  final double codEarningsHeld;
  final double pendingPaymentEarnings;
  final bool reconciliationRequired;
  final bool? campaignRewardsWithdrawable;

  factory EarningsSummary.fromJson(Map<String, dynamic> json) =>
      EarningsSummary(
        pending: _asDouble(json['pending']),
        paid: _asDouble(json['paid']),
        today: _asDouble(json['today']),
        week: _asDouble(json['week']),
        month: _asDouble(json['month']),
        year: _asDouble(json['year']),
        bonuses: _asDouble(json['bonuses']),
        deductions: _asDouble(json['deductions']),
        withdrawn: _asDouble(json['withdrawn']),
        cashCollected: (json['cash_collected'] ?? json['cash_held']) == null
            ? null
            : _asDouble(json['cash_collected'] ?? json['cash_held']),
        availableBalance: _asDouble(json['available_balance']),
        payoutMin: _asDouble(json['payout_min'] ?? json['minimum_payout']),
        platformFeePercent: _asDouble(json['platform_fee_percent']),
        currency: json['currency']?.toString() ?? 'SAR',
        codEarningsHeld: _asDouble(json['cod_earnings_held']),
        pendingPaymentEarnings: _asDouble(json['pending_payment_earnings']),
        reconciliationRequired: json['reconciliation_required'] == true,
        campaignRewardsWithdrawable:
            json['campaign_rewards_withdrawable'] is bool
                ? json['campaign_rewards_withdrawable'] as bool
                : null,
      );
}

class DeliveryEarningsReport {
  const DeliveryEarningsReport({
    required this.period,
    required this.from,
    required this.to,
    required this.grossEarnings,
    required this.bonuses,
    required this.deductions,
    required this.netEarnings,
    required this.deliveriesCount,
    required this.averagePerDelivery,
    required this.dailyBreakdown,
  });

  final String period;
  final String from;
  final String to;
  final double grossEarnings;
  final double bonuses;
  final double deductions;
  final double netEarnings;
  final int deliveriesCount;
  final double averagePerDelivery;
  final List<Map<String, dynamic>> dailyBreakdown;

  factory DeliveryEarningsReport.fromJson(Map<String, dynamic> json) =>
      DeliveryEarningsReport(
        period: (json['period'] ?? 'month').toString(),
        from: (json['from'] ?? '').toString(),
        to: (json['to'] ?? '').toString(),
        grossEarnings: _asDouble(json['gross_earnings']),
        bonuses: _asDouble(json['bonuses']),
        deductions: _asDouble(json['deductions']),
        netEarnings: _asDouble(json['net_earnings']),
        deliveriesCount: _asInt(json['deliveries_count']),
        averagePerDelivery: _asDouble(json['average_per_delivery']),
        dailyBreakdown: (json['daily_breakdown'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList(),
      );
}

class EarningEntry {
  const EarningEntry({
    required this.id,
    required this.amount,
    required this.status,
    required this.statusLabel,
    this.orderNumber,
    this.zone,
    this.createdAt,
  });

  final int id;
  final double amount;
  final String status;
  final String statusLabel;
  final String? orderNumber;
  final String? zone;
  final DateTime? createdAt;

  factory EarningEntry.fromJson(Map<String, dynamic> json) => EarningEntry(
        id: _asInt(json['id']),
        amount: _asDouble(json['net_amount'] ?? json['amount']),
        status: json['status']?.toString() ?? 'pending',
        statusLabel: json['status_label']?.toString() ?? 'مستحق',
        orderNumber: json['order_number']?.toString(),
        zone: json['zone']?.toString(),
        createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      );
}

class WalletTransaction {
  const WalletTransaction({
    required this.id,
    required this.kind,
    required this.amount,
    required this.status,
    required this.title,
    this.occurredAt,
  });

  final String id;
  final String kind;
  final double amount;
  final String status;
  final String title;
  final DateTime? occurredAt;

  bool get isCredit => amount >= 0;

  factory WalletTransaction.fromJson(Map<String, dynamic> json) =>
      WalletTransaction(
        id: json['id']?.toString() ?? '',
        kind: json['kind']?.toString() ?? 'earning',
        amount: _asDouble(json['amount']),
        status: json['status']?.toString() ?? '',
        title: json['title']?.toString() ?? '',
        occurredAt: DateTime.tryParse(json['occurred_at']?.toString() ?? ''),
      );
}

class WalletSummary {
  const WalletSummary({
    required this.balance,
    required this.earnedTotal,
    required this.paidTotal,
    required this.inTransfer,
    required this.payoutMin,
    required this.hasPayoutMethod,
    this.payoutMethod,
    this.currency = 'SAR',
  });

  final double balance;
  final double earnedTotal;
  final double paidTotal;
  final double inTransfer;
  final double payoutMin;
  final bool hasPayoutMethod;
  final String? payoutMethod;
  final String currency;

  factory WalletSummary.fromJson(Map<String, dynamic> json) => WalletSummary(
        balance: _asDouble(json['balance'] ?? json['available_balance']),
        earnedTotal: _asDouble(json['earned_total'] ?? json['total_earnings']),
        paidTotal: _asDouble(json['paid_total'] ?? json['paid']),
        inTransfer: _asDouble(json['in_transfer']),
        payoutMin: _asDouble(json['payout_min'] ?? json['minimum_payout']),
        hasPayoutMethod: _asBool(json['has_payout_method']),
        payoutMethod: json['payout_method']?.toString(),
        currency: json['currency']?.toString() ?? 'SAR',
      );
}

class DeliveryPayoutModel {
  const DeliveryPayoutModel({
    required this.id,
    required this.amount,
    required this.netAmount,
    required this.fee,
    required this.status,
    required this.statusLabel,
    this.reference,
    this.requestedAt,
    this.failureReason,
  });

  final int id;
  final double amount;
  final double netAmount;
  final double fee;
  final String status;
  final String statusLabel;
  final String? reference;
  final DateTime? requestedAt;
  final String? failureReason;

  factory DeliveryPayoutModel.fromJson(Map<String, dynamic> json) =>
      DeliveryPayoutModel(
        id: _asInt(json['id']),
        amount: _asDouble(json['amount']),
        netAmount: _asDouble(json['net_amount']),
        fee: _asDouble(json['fee']),
        status: json['status']?.toString() ?? 'pending',
        statusLabel: json['status_label']?.toString() ?? 'قيد المراجعة',
        reference: json['reference']?.toString(),
        requestedAt: DateTime.tryParse(json['requested_at']?.toString() ?? ''),
        failureReason: json['failure_reason']?.toString(),
      );
}

class DeliveryPerformance {
  const DeliveryPerformance({
    required this.delivered,
    required this.failed,
    required this.rewardsWon,
    required this.streakDays,
    this.successRate,
    this.onTimeRate,
    this.ratingAverage,
    this.ratingsCount = 0,
  });

  final int delivered;
  final int failed;
  final int rewardsWon;
  final int streakDays;
  final double? successRate;
  final double? onTimeRate;
  final double? ratingAverage;
  final int ratingsCount;

  factory DeliveryPerformance.fromJson(Map<String, dynamic> json) =>
      DeliveryPerformance(
        delivered: _asInt(json['delivered'] ?? json['completed_deliveries']),
        failed: _asInt(json['failed'] ?? json['failed_deliveries']),
        rewardsWon: _asInt(json['rewards_won']),
        streakDays: _asInt(json['streak_days']),
        successRate: (json['success_rate'] ?? json['completion_rate']) == null
            ? null
            : _asDouble(json['success_rate'] ?? json['completion_rate']),
        onTimeRate: json['on_time_rate'] == null
            ? null
            : _asDouble(json['on_time_rate']),
        ratingAverage:
            (json['rating_average'] ?? json['average_rating']) == null
                ? null
                : _asDouble(json['rating_average'] ?? json['average_rating']),
        ratingsCount: _asInt(json['ratings_count']),
      );
}

class DeliveryRatingItem {
  const DeliveryRatingItem(
      {required this.id, required this.rating, this.comment, this.createdAt});

  final int id;
  final int rating;
  final String? comment;
  final DateTime? createdAt;

  factory DeliveryRatingItem.fromJson(Map<String, dynamic> json) =>
      DeliveryRatingItem(
        id: _asInt(json['id']),
        rating: _asInt(json['rating']),
        comment: json['comment']?.toString(),
        createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      );
}

class DeliveryRatingsPage {
  const DeliveryRatingsPage(
      {required this.items, this.average, this.total = 0});

  final List<DeliveryRatingItem> items;
  final double? average;
  final int total;

  factory DeliveryRatingsPage.fromJson(Map<String, dynamic> json) {
    final raw = json['data'];
    final meta = json['meta'] is Map
        ? Map<String, dynamic>.from(json['meta'] as Map)
        : const <String, dynamic>{};
    return DeliveryRatingsPage(
      items: raw is List
          ? raw
              .whereType<Map>()
              .map((e) =>
                  DeliveryRatingItem.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const <DeliveryRatingItem>[],
      average: meta['average'] == null ? null : _asDouble(meta['average']),
      total: _asInt(meta['total']),
    );
  }
}

class DeliveryRewardItem {
  const DeliveryRewardItem({
    required this.id,
    required this.title,
    required this.type,
    required this.amount,
    required this.progress,
    required this.target,
    required this.progressPercent,
    required this.status,
    this.points = 0,
    this.description,
    this.endsAt,
    this.awardedAt,
  });

  final int id;
  final String title;
  final String type;
  final double amount;
  final double progress;
  final double target;
  final double progressPercent;
  final String status;
  final int points;
  final String? description;
  final DateTime? endsAt;
  final DateTime? awardedAt;

  factory DeliveryRewardItem.fromJson(Map<String, dynamic> json) =>
      DeliveryRewardItem(
        id: _asInt(json['id']),
        title: json['title']?.toString() ?? '',
        type: json['type']?.toString() ?? 'bonus',
        amount: _asDouble(json['amount'] ?? json['cash_bonus']),
        progress: _asDouble(json['progress'] ?? json['current']),
        target: _asDouble(json['target']),
        progressPercent: _asDouble(json['progress_percent']),
        status: json['status']?.toString() ?? 'pending',
        points: _asInt(json['points'] ?? json['reward_points']),
        description: json['description']?.toString(),
        endsAt: DateTime.tryParse(json['ends_at']?.toString() ?? ''),
        awardedAt: DateTime.tryParse(json['awarded_at']?.toString() ?? ''),
      );
}

class DeliveryRewardsSummary {
  const DeliveryRewardsSummary({
    required this.active,
    required this.history,
    required this.totalEarned,
    this.points,
    this.tier,
    this.tierLabel,
    this.nextTier,
    this.nextTierPoints,
    this.progressPercent = 0,
    this.challenges = const [],
  });

  final List<DeliveryRewardItem> active;
  final List<DeliveryRewardItem> history;
  final double totalEarned;
  final int? points;
  final String? tier;
  final String? tierLabel;
  final String? nextTier;
  final int? nextTierPoints;
  final int progressPercent;
  final List<Map<String, dynamic>> challenges;

  factory DeliveryRewardsSummary.fromJson(Map<String, dynamic> json) {
    List<DeliveryRewardItem> parse(dynamic raw) => raw is List
        ? raw
            .whereType<Map>()
            .map((e) =>
                DeliveryRewardItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <DeliveryRewardItem>[];
    return DeliveryRewardsSummary(
      active: parse(json['active']),
      history: parse(json['history']),
      totalEarned: _asDouble(json['total_earned'] ?? json['cash_bonus_total']),
      points: json['points'] == null ? null : _asInt(json['points']),
      tier: json['tier']?.toString(),
      tierLabel: json['tier_label']?.toString(),
      nextTier: json['next_tier']?.toString(),
      nextTierPoints: json['next_tier_points'] == null
          ? null
          : _asInt(json['next_tier_points']),
      progressPercent: _asInt(json['progress_percent']),
      challenges: (json['challenges'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
    );
  }
}

class DeliveryDocumentModel {
  const DeliveryDocumentModel({
    required this.id,
    required this.documentType,
    required this.documentTypeLabel,
    required this.reviewStatus,
    required this.reviewStatusLabel,
    required this.expiresSoon,
    required this.isExpired,
    this.documentNumber,
    this.fileUrl,
    this.expiresAt,
    this.rejectionReason,
  });

  final int id;
  final String documentType;
  final String documentTypeLabel;
  final String reviewStatus;
  final String reviewStatusLabel;
  final bool expiresSoon;
  final bool isExpired;
  final String? documentNumber;
  final String? fileUrl;
  final DateTime? expiresAt;
  final String? rejectionReason;

  bool get isApproved => reviewStatus == 'approved';
  bool get isRejected => reviewStatus == 'rejected';

  factory DeliveryDocumentModel.fromJson(Map<String, dynamic> json) =>
      DeliveryDocumentModel(
        id: _asInt(json['id']),
        documentType: json['document_type']?.toString() ?? '',
        documentTypeLabel: json['document_type_label']?.toString() ?? '',
        reviewStatus: json['review_status']?.toString() ?? 'pending',
        reviewStatusLabel:
            json['review_status_label']?.toString() ?? 'قيد المراجعة',
        expiresSoon: _asBool(json['expires_soon']),
        isExpired: _asBool(json['is_expired']),
        documentNumber: json['document_number']?.toString(),
        fileUrl: json['file_url']?.toString(),
        expiresAt: DateTime.tryParse(json['expires_at']?.toString() ?? ''),
        rejectionReason:
            (json['rejection_reason'] ?? json['review_notes'])?.toString(),
      );
}

class DeliveryTicketMessage {
  const DeliveryTicketMessage(
      {required this.id,
      required this.senderType,
      required this.message,
      this.createdAt});

  final int id;
  final String senderType;
  final String message;
  final DateTime? createdAt;

  factory DeliveryTicketMessage.fromJson(Map<String, dynamic> json) =>
      DeliveryTicketMessage(
        id: _asInt(json['id']),
        senderType: json['sender_type']?.toString() ?? 'driver',
        message: json['message']?.toString() ?? '',
        createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      );
}

class DeliveryTicketModel {
  const DeliveryTicketModel({
    required this.id,
    required this.ticketNumber,
    required this.category,
    required this.categoryLabel,
    required this.subject,
    required this.description,
    required this.status,
    required this.statusLabel,
    required this.priority,
    this.createdAt,
    this.messages = const <DeliveryTicketMessage>[],
  });

  final int id;
  final String ticketNumber;
  final String category;
  final String categoryLabel;
  final String subject;
  final String description;
  final String status;
  final String statusLabel;
  final String priority;
  final DateTime? createdAt;
  final List<DeliveryTicketMessage> messages;

  factory DeliveryTicketModel.fromJson(Map<String, dynamic> json,
          {bool withMessages = false}) =>
      DeliveryTicketModel(
        id: _asInt(json['id']),
        ticketNumber: json['ticket_number']?.toString() ?? '',
        category: json['category']?.toString() ?? 'other',
        categoryLabel: json['category_label']?.toString() ?? 'أخرى',
        subject: json['subject']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
        status: json['status']?.toString() ?? 'open',
        statusLabel: json['status_label']?.toString() ?? 'مفتوحة',
        priority: json['priority']?.toString() ?? 'normal',
        createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
        messages: withMessages && json['messages'] is List
            ? (json['messages'] as List)
                .whereType<Map>()
                .map((e) => DeliveryTicketMessage.fromJson(
                    Map<String, dynamic>.from(e)))
                .toList()
            : const <DeliveryTicketMessage>[],
      );
}

class SafetyIncidentModel {
  const SafetyIncidentModel({
    required this.id,
    required this.incidentType,
    required this.incidentTypeLabel,
    required this.status,
    this.description,
    this.createdAt,
  });

  final int id;
  final String incidentType;
  final String incidentTypeLabel;
  final String status;
  final String? description;
  final DateTime? createdAt;

  factory SafetyIncidentModel.fromJson(Map<String, dynamic> json) =>
      SafetyIncidentModel(
        id: _asInt(json['id']),
        incidentType: json['incident_type']?.toString() ?? 'other',
        incidentTypeLabel: json['incident_type_label']?.toString() ?? 'أخرى',
        status: json['status']?.toString() ?? 'open',
        description: json['description']?.toString(),
        createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      );
}

class DeliveryAccountApprovalStatus {
  const DeliveryAccountApprovalStatus({
    required this.status,
    this.applicationNumber,
    this.submittedAt,
    this.reason,
    this.missingDocuments = const [],
    this.canAppeal = false,
  });

  final String
      status; // pending | documents_required | rejected | suspended | active
  final String? applicationNumber;
  final String? submittedAt;
  final String? reason;
  final List<String> missingDocuments;
  final bool canAppeal;

  factory DeliveryAccountApprovalStatus.fromJson(Map<String, dynamic> json) =>
      DeliveryAccountApprovalStatus(
        status: (json['account_status'] ??
                json['driver_status'] ??
                json['user_status'] ??
                'pending')
            .toString(),
        applicationNumber: json['application_number']?.toString(),
        submittedAt: json['submitted_at']?.toString(),
        reason: (json['status_reason'] ?? json['reason'])?.toString(),
        missingDocuments: (json['missing_documents'] as List? ?? const [])
            .map((e) => e.toString())
            .toList(),
        canAppeal: _asBool(json['can_appeal']),
      );
}
