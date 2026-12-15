import 'parsing.dart';

class AppNotification {
  final int id;
  final int? claimId;
  final String? claimReference;
  final String title;
  final String message;
  final String type; // info | warning | success | error
  final bool isRead;
  final DateTime? createdAt;

  const AppNotification({
    required this.id,
    this.claimId,
    this.claimReference,
    required this.title,
    required this.message,
    this.type = 'info',
    this.isRead = false,
    this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: parseInt(json['id']),
      claimId: json['claim_id'] == null ? null : parseInt(json['claim_id']),
      claimReference: json['claim_reference']?.toString(),
      title: parseString(json['title']),
      message: parseString(json['message']),
      type: parseString(json['type'], 'info'),
      isRead: json['is_read'] as bool? ?? false,
      createdAt: parseDateTime(json['created_at']),
    );
  }
}

class ClaimStats {
  final int totalClaims;
  final int pendingClaims;
  final int approvedClaims;
  final int rejectedClaims;
  final int underReviewClaims;
  final int highRiskClaims;
  final double totalEstimatedCost;
  final int unreadNotifications;
  final double approvalRate;
  final Map<String, int> statusBreakdown;
  final List<MonthlyCount> monthlyClaims;
  final List<ClaimSummary> recentClaims;
  final String aiInsight;

  const ClaimStats({
    this.totalClaims = 0,
    this.pendingClaims = 0,
    this.approvedClaims = 0,
    this.rejectedClaims = 0,
    this.underReviewClaims = 0,
    this.highRiskClaims = 0,
    this.totalEstimatedCost = 0,
    this.unreadNotifications = 0,
    this.approvalRate = 0,
    this.statusBreakdown = const {},
    this.monthlyClaims = const [],
    this.recentClaims = const [],
    this.aiInsight = '',
  });

  factory ClaimStats.fromJson(Map<String, dynamic> json) {
    return ClaimStats(
      totalClaims: parseInt(json['total_claims']),
      pendingClaims: parseInt(json['pending_claims']),
      approvedClaims: parseInt(json['approved_claims']),
      rejectedClaims: parseInt(json['rejected_claims']),
      underReviewClaims: parseInt(json['under_review_claims']),
      highRiskClaims: parseInt(json['high_risk_claims']),
      totalEstimatedCost: parseDouble(json['total_estimated_cost']) ?? 0,
      unreadNotifications: parseInt(json['unread_notifications']),
      approvalRate: parseDouble(json['approval_rate']) ?? 0,
      statusBreakdown: (json['status_breakdown'] as Map? ?? {}).map(
        (key, value) => MapEntry(key.toString(), parseInt(value)),
      ),
      monthlyClaims: (json['monthly_claims'] as List? ?? [])
          .map((item) => MonthlyCount.fromJson(parseMap(item)))
          .toList(),
      recentClaims: (json['recent_claims'] as List? ?? [])
          .map((item) => ClaimSummary.fromJson(parseMap(item)))
          .toList(),
      aiInsight: parseString(json['ai_insight']),
    );
  }

  static const ClaimStats empty = ClaimStats();
}

class MonthlyCount {
  final String month;
  final int count;

  const MonthlyCount({required this.month, required this.count});

  factory MonthlyCount.fromJson(Map<String, dynamic> json) {
    return MonthlyCount(
      month: parseString(json['month']),
      count: parseInt(json['count']),
    );
  }
}

/// Lightweight claim representation used in dashboard recent lists.
class ClaimSummary {
  final int id;
  final String claimReference;
  final String status;
  final String statusLabel;
  final String vehicleRegistration;
  final String? vehicleModel;
  final double? estimatedRepairCost;
  final String? riskLevel;
  final int progressPercent;
  final DateTime? createdAt;

  const ClaimSummary({
    required this.id,
    required this.claimReference,
    required this.status,
    required this.statusLabel,
    required this.vehicleRegistration,
    this.vehicleModel,
    this.estimatedRepairCost,
    this.riskLevel,
    this.progressPercent = 0,
    this.createdAt,
  });

  factory ClaimSummary.fromJson(Map<String, dynamic> json) {
    return ClaimSummary(
      id: parseInt(json['id']),
      claimReference: parseString(json['claim_reference']),
      status: parseString(json['status'], 'submitted'),
      statusLabel: parseString(json['status_label'], 'Claim Submitted'),
      vehicleRegistration: parseString(json['vehicle_registration']),
      vehicleModel: json['vehicle_model']?.toString(),
      estimatedRepairCost: parseDouble(json['estimated_repair_cost']),
      riskLevel: json['risk_level']?.toString(),
      progressPercent: parseInt(json['progress_percent']),
      createdAt: parseDateTime(json['created_at']),
    );
  }
}
