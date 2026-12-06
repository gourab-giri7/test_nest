import 'package:cloud_firestore/cloud_firestore.dart';

/// Organization-scoped subscription stored at
/// `organizations/{orgId}/subscription/current`.
class MembershipSubscription {
  final String planId;
  final String planName;
  final String status; // active | expired | pending | suspended
  final DateTime? startAt;
  final DateTime? expiresAt;
  final int studentLimit;
  final int monthlyExamLimit;
  final DateTime? currentPeriodStart;
  final DateTime? currentPeriodEnd;
  final DateTime? activatedAt;
  final DateTime? updatedAt;

  const MembershipSubscription({
    required this.planId,
    required this.planName,
    required this.status,
    this.startAt,
    this.expiresAt,
    required this.studentLimit,
    required this.monthlyExamLimit,
    this.currentPeriodStart,
    this.currentPeriodEnd,
    this.activatedAt,
    this.updatedAt,
  });

  /// Client-side expiry evaluation. Never silently extends an expired plan.
  bool isExpiredAt([DateTime? now]) {
    final current = now ?? DateTime.now();
    if (status.toLowerCase() == 'expired') return true;
    if (expiresAt != null && !current.isBefore(expiresAt!)) {
      return true;
    }
    return false;
  }

  bool get isExpired => isExpiredAt();

  bool isActiveAt([DateTime? now]) {
    if (isExpiredAt(now)) return false;
    return status.toLowerCase() == 'active';
  }

  bool get isActive => isActiveAt();

  String effectiveStatus([DateTime? now]) {
    if (isExpiredAt(now)) return 'expired';
    if (status.trim().isEmpty) return 'pending';
    return status.trim().toLowerCase();
  }

  /// Resolves the active billing window for monthly exam counting.
  (DateTime, DateTime) billingPeriodWindow([DateTime? now]) {
    final current = now ?? DateTime.now();
    if (currentPeriodStart != null &&
        currentPeriodEnd != null &&
        currentPeriodEnd!.isAfter(currentPeriodStart!)) {
      return (currentPeriodStart!, currentPeriodEnd!);
    }
    final monthStart = DateTime(current.year, current.month, 1);
    final monthEnd = DateTime(current.year, current.month + 1, 1);
    return (monthStart, monthEnd);
  }

  factory MembershipSubscription.fromJson(Map<String, dynamic> json) {
    return MembershipSubscription(
      planId: (json['planId'] ?? '').toString().trim(),
      planName: (json['planName'] ?? '').toString().trim(),
      status: (json['status'] ?? 'pending').toString().trim().toLowerCase(),
      startAt: _parseDate(json['startAt']),
      expiresAt: _parseDate(json['expiresAt']),
      studentLimit: _parseInt(json['studentLimit']),
      monthlyExamLimit: _parseInt(json['monthlyExamLimit']),
      currentPeriodStart: _parseDate(json['currentPeriodStart']),
      currentPeriodEnd: _parseDate(json['currentPeriodEnd']),
      activatedAt: _parseDate(json['activatedAt']),
      updatedAt: _parseDate(json['updatedAt']),
    );
  }

  Map<String, dynamic> toJson() => {
        'planId': planId,
        'planName': planName,
        'status': status,
        if (startAt != null) 'startAt': Timestamp.fromDate(startAt!),
        if (expiresAt != null) 'expiresAt': Timestamp.fromDate(expiresAt!),
        'studentLimit': studentLimit,
        'monthlyExamLimit': monthlyExamLimit,
        if (currentPeriodStart != null)
          'currentPeriodStart': Timestamp.fromDate(currentPeriodStart!),
        if (currentPeriodEnd != null)
          'currentPeriodEnd': Timestamp.fromDate(currentPeriodEnd!),
        if (activatedAt != null)
          'activatedAt': Timestamp.fromDate(activatedAt!),
        if (updatedAt != null) 'updatedAt': Timestamp.fromDate(updatedAt!),
      };

  static int _parseInt(dynamic v) {
    if (v is num) return v.toInt();
    return int.tryParse((v ?? '').toString().trim()) ?? 0;
  }

  static DateTime? _parseDate(dynamic v) {
    if (v is Timestamp) return v.toDate();
    if (v is DateTime) return v;
    if (v is String) return DateTime.tryParse(v);
    return null;
  }
}
