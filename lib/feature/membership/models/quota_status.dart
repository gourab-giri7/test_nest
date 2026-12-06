import 'membership_subscription.dart';

/// Current usage snapshot for an organization against its subscription limits.
class MembershipUsageSnapshot {
  final int activeStudents;
  final int monthlyPublishedExams;
  final MembershipSubscription? subscription;
  final bool hasConfiguredPlan;

  const MembershipUsageSnapshot({
    required this.activeStudents,
    required this.monthlyPublishedExams,
    required this.subscription,
    required this.hasConfiguredPlan,
  });

  int get studentLimit => subscription?.studentLimit ?? 0;
  int get monthlyExamLimit => subscription?.monthlyExamLimit ?? 0;

  int get remainingStudents =>
      (studentLimit - activeStudents).clamp(0, studentLimit);
  int get remainingMonthlyExams =>
      (monthlyExamLimit - monthlyPublishedExams).clamp(0, monthlyExamLimit);

  bool get isExpired => subscription?.isExpired ?? false;
}

/// Result of validating a quota-consuming action (student activation or exam publish).
class QuotaCheckResult {
  final bool allowed;
  final String? reason;
  final int currentUsage;
  final int limit;
  final bool isExpired;

  const QuotaCheckResult({
    required this.allowed,
    this.reason,
    this.currentUsage = 0,
    this.limit = 0,
    this.isExpired = false,
  });

  const QuotaCheckResult.allow({
    this.currentUsage = 0,
    this.limit = 0,
  })  : allowed = true,
        reason = null,
        isExpired = false;

  const QuotaCheckResult.deny({
    required this.reason,
    this.currentUsage = 0,
    this.limit = 0,
    this.isExpired = false,
  }) : allowed = false;
}

/// Exception thrown when a membership quota or expiry check blocks an operation.
class MembershipQuotaException implements Exception {
  final String message;
  final bool isExpired;

  const MembershipQuotaException(this.message, {this.isExpired = false});

  @override
  String toString() => message;
}
