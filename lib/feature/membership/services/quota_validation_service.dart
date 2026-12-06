import '../models/membership_subscription.dart';
import '../models/quota_status.dart';
import '../repositories/membership_repository.dart';

/// Validates student and monthly exam quotas against the organization's
/// active subscription (or Firestore Free plan fallback).
class QuotaValidationService {
  final MembershipRepository _repository;

  QuotaValidationService({MembershipRepository? repository})
      : _repository = repository ?? MembershipRepository();

  /// Computes current usage and limits for [orgId].
  Future<MembershipUsageSnapshot> getUsageSnapshot(String orgId) async {
    final subscription = await _repository.fetchEffectiveSubscription(orgId);
    final activeStudents = await _repository.countActiveStudents(orgId);

    final (periodStart, periodEnd) =
        subscription?.billingPeriodWindow() ??
        (
          DateTime(DateTime.now().year, DateTime.now().month, 1),
          DateTime(DateTime.now().year, DateTime.now().month + 1, 1),
        );

    final monthlyExams = await _repository.countMonthlyPublishedExams(
      orgId,
      periodStart,
      periodEnd,
    );

    return MembershipUsageSnapshot(
      activeStudents: activeStudents,
      monthlyPublishedExams: monthlyExams,
      subscription: subscription,
      hasConfiguredPlan: subscription != null,
    );
  }

  /// Checks whether a new student ([studentUid]) can be activated in [orgId].
  ///
  /// - Duplicate approvals for an already-active student are allowed without
  ///   consuming extra quota.
  /// - Expired or inactive subscriptions block new activations.
  /// - If neither an org subscription nor `membershipPlans/free` is configured
  ///   in Firestore, returns allow (so unconfigured environments don't crash).
  Future<QuotaCheckResult> canActivateStudent(
    String orgId, {
    String? studentUid,
  }) async {
    final cleanOrgId = orgId.trim();
    if (cleanOrgId.isEmpty) {
      return const QuotaCheckResult.allow();
    }

    if (studentUid != null && studentUid.trim().isNotEmpty) {
      final alreadyActive = await _repository.isStudentAlreadyActive(
        cleanOrgId,
        studentUid.trim(),
      );
      if (alreadyActive) {
        return const QuotaCheckResult.allow();
      }
    }

    final subscription =
        await _repository.fetchEffectiveSubscription(cleanOrgId);
    if (subscription == null) {
      return const QuotaCheckResult.allow();
    }

    if (subscription.isExpired) {
      return QuotaCheckResult.deny(
        reason:
            'Your ${subscription.planName.isNotEmpty ? subscription.planName : "membership"} plan has expired. Please renew your membership to admit new students.',
        limit: subscription.studentLimit,
        isExpired: true,
      );
    }

    if (!subscription.isActive) {
      return QuotaCheckResult.deny(
        reason:
            'Your membership is currently ${subscription.effectiveStatus()}. Please activate a plan to admit new students.',
        limit: subscription.studentLimit,
      );
    }

    final activeCount = await _repository.countActiveStudents(cleanOrgId);
    if (subscription.studentLimit > 0 &&
        activeCount >= subscription.studentLimit) {
      return QuotaCheckResult.deny(
        reason:
            'Student limit reached ($activeCount/${subscription.studentLimit} active students on ${subscription.planName}). Upgrade your membership plan to admit more students.',
        currentUsage: activeCount,
        limit: subscription.studentLimit,
      );
    }

    return QuotaCheckResult.allow(
      currentUsage: activeCount,
      limit: subscription.studentLimit,
    );
  }

  /// Checks whether an exam can be published in [orgId].
  ///
  /// - Drafts do not call this check.
  /// - Duplicate publish attempts for an already-published [existingExamId]
  ///   do not consume quota twice.
  /// - Expired or inactive subscriptions block publishing new exams.
  Future<QuotaCheckResult> canPublishExam(
    String orgId, {
    String? existingExamId,
  }) async {
    final cleanOrgId = orgId.trim();
    if (cleanOrgId.isEmpty) {
      return const QuotaCheckResult.allow();
    }

    if (existingExamId != null && existingExamId.trim().isNotEmpty) {
      final alreadyPublished = await _repository.isExamAlreadyPublished(
        cleanOrgId,
        existingExamId.trim(),
      );
      if (alreadyPublished) {
        return const QuotaCheckResult.allow();
      }
    }

    final subscription =
        await _repository.fetchEffectiveSubscription(cleanOrgId);
    if (subscription == null) {
      return const QuotaCheckResult.allow();
    }

    if (subscription.isExpired) {
      return QuotaCheckResult.deny(
        reason:
            'Your ${subscription.planName.isNotEmpty ? subscription.planName : "membership"} plan has expired. Please renew your membership to publish new exams.',
        limit: subscription.monthlyExamLimit,
        isExpired: true,
      );
    }

    if (!subscription.isActive) {
      return QuotaCheckResult.deny(
        reason:
            'Your membership is currently ${subscription.effectiveStatus()}. Please activate a plan to publish exams.',
        limit: subscription.monthlyExamLimit,
      );
    }

    final (periodStart, periodEnd) = subscription.billingPeriodWindow();
    final publishedCount = await _repository.countMonthlyPublishedExams(
      cleanOrgId,
      periodStart,
      periodEnd,
    );

    if (subscription.monthlyExamLimit > 0 &&
        publishedCount >= subscription.monthlyExamLimit) {
      return QuotaCheckResult.deny(
        reason:
            'Monthly exam limit reached ($publishedCount/${subscription.monthlyExamLimit} exams on ${subscription.planName}). Upgrade your membership plan to publish more exams this period.',
        currentUsage: publishedCount,
        limit: subscription.monthlyExamLimit,
      );
    }

    return QuotaCheckResult.allow(
      currentUsage: publishedCount,
      limit: subscription.monthlyExamLimit,
    );
  }

  /// Convenience helper for evaluating quota directly on a [MembershipSubscription]
  /// and precomputed counts (useful for unit tests and UI state).
  static QuotaCheckResult evaluateStudentLimit({
    required MembershipSubscription subscription,
    required int activeStudents,
    DateTime? now,
  }) {
    if (subscription.isExpiredAt(now)) {
      return QuotaCheckResult.deny(
        reason: 'Membership expired.',
        currentUsage: activeStudents,
        limit: subscription.studentLimit,
        isExpired: true,
      );
    }
    if (!subscription.isActiveAt(now)) {
      return QuotaCheckResult.deny(
        reason: 'Membership is not active.',
        currentUsage: activeStudents,
        limit: subscription.studentLimit,
      );
    }
    if (subscription.studentLimit > 0 &&
        activeStudents >= subscription.studentLimit) {
      return QuotaCheckResult.deny(
        reason: 'Student quota reached.',
        currentUsage: activeStudents,
        limit: subscription.studentLimit,
      );
    }
    return QuotaCheckResult.allow(
      currentUsage: activeStudents,
      limit: subscription.studentLimit,
    );
  }

  /// Convenience helper for evaluating monthly exam quota directly.
  static QuotaCheckResult evaluateExamLimit({
    required MembershipSubscription subscription,
    required int monthlyPublishedExams,
    DateTime? now,
  }) {
    if (subscription.isExpiredAt(now)) {
      return QuotaCheckResult.deny(
        reason: 'Membership expired.',
        currentUsage: monthlyPublishedExams,
        limit: subscription.monthlyExamLimit,
        isExpired: true,
      );
    }
    if (!subscription.isActiveAt(now)) {
      return QuotaCheckResult.deny(
        reason: 'Membership is not active.',
        currentUsage: monthlyPublishedExams,
        limit: subscription.monthlyExamLimit,
      );
    }
    if (subscription.monthlyExamLimit > 0 &&
        monthlyPublishedExams >= subscription.monthlyExamLimit) {
      return QuotaCheckResult.deny(
        reason: 'Monthly exam quota reached.',
        currentUsage: monthlyPublishedExams,
        limit: subscription.monthlyExamLimit,
      );
    }
    return QuotaCheckResult.allow(
      currentUsage: monthlyPublishedExams,
      limit: subscription.monthlyExamLimit,
    );
  }
}
