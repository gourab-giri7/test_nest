import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:test_nest/core/utils/theme/theme.dart';
import 'package:test_nest/core/widgets/glass_ui.dart';

import '../models/membership_plan.dart';
import '../models/membership_request.dart';
import '../models/quota_status.dart';

/// Displays Section A: Current Membership status, expiry, and usage bars.
class CurrentMembershipCard extends StatelessWidget {
  final MembershipUsageSnapshot? usage;
  final bool hasSubmittedRequest;

  const CurrentMembershipCard({
    super.key,
    required this.usage,
    required this.hasSubmittedRequest,
  });

  @override
  Widget build(BuildContext context) {
    final sub = usage?.subscription;
    final activeStudents = usage?.activeStudents ?? 0;
    final monthlyExams = usage?.monthlyPublishedExams ?? 0;

    if (sub == null) {
      return GlassCard(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.warningSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.warning_amber_rounded,
                color: AppColors.warning,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'No Active Subscription Configured',
                    style: AppTypography.titleMedium,
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Membership plans are not yet configured in Firestore.',
                    style: AppTypography.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final status = sub.effectiveStatus();
    final (badgeBg, badgeFg, badgeLabel) = switch (status) {
      'active' => (AppColors.successSoft, AppColors.success, 'Active'),
      'expired' => (AppColors.dangerSoft, AppColors.danger, 'Expired'),
      _ => (AppColors.warningSoft, AppColors.warning, 'Pending'),
    };

    final expiryText = sub.expiresAt != null
        ? DateFormat('dd MMM yyyy').format(sub.expiresAt!)
        : (sub.planId == 'free' ? 'No expiry (Free Tier)' : 'Not set');

    return GlassCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'CURRENT MEMBERSHIP',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      sub.planName.isNotEmpty ? sub.planName : sub.planId,
                      style: AppTypography.titleLarge,
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  badgeLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.event_available_rounded,
                size: 16,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                'Expires: $expiryText',
                style: AppTypography.bodySmall,
              ),
            ],
          ),
          if (sub.isExpired) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.dangerSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                children: [
                  Icon(Icons.error_outline, size: 18, color: AppColors.danger),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Your membership has expired. Existing data remains safe, but new student admissions and exam publishing are paused until renewed.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.danger,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (hasSubmittedRequest) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.warningSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                children: [
                  Icon(Icons.hourglass_top_rounded,
                      size: 18, color: AppColors.warning),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Payment submitted successfully. Your membership will be activated after verification.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.warning,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          _QuotaUsageBar(
            label: 'Active Students',
            used: activeStudents,
            limit: sub.studentLimit,
            remaining: usage?.remainingStudents ?? 0,
            color: AppColors.primary,
          ),
          const SizedBox(height: 12),
          _QuotaUsageBar(
            label: 'Exams Published This Period',
            used: monthlyExams,
            limit: sub.monthlyExamLimit,
            remaining: usage?.remainingMonthlyExams ?? 0,
            color: AppColors.secondaryDark,
          ),
        ],
      ),
    );
  }
}

class _QuotaUsageBar extends StatelessWidget {
  final String label;
  final int used;
  final int limit;
  final int remaining;
  final Color color;

  const _QuotaUsageBar({
    required this.label,
    required this.used,
    required this.limit,
    required this.remaining,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final ratio = limit > 0 ? (used / limit).clamp(0.0, 1.0) : 0.0;
    final isNearLimit = limit > 0 && used >= limit;
    final barColor = isNearLimit ? AppColors.danger : color;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: AppTypography.bodySmall),
            Text(
              '$used / $limit  ($remaining left)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isNearLimit ? AppColors.danger : AppColors.text,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 8,
            backgroundColor: AppColors.surfaceAlt,
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        ),
      ],
    );
  }
}

/// Displays Section B: Individual Plan Card.
class MembershipPlanCard extends StatelessWidget {
  final MembershipPlan plan;
  final bool isCurrentPlan;
  final bool isCurrentExpired;
  final bool isPaymentReady;
  final bool isSubmitting;
  final bool hasSubmittedRequest;
  final VoidCallback onSelect;

  const MembershipPlanCard({
    super.key,
    required this.plan,
    required this.isCurrentPlan,
    required this.isCurrentExpired,
    required this.isPaymentReady,
    required this.isSubmitting,
    required this.hasSubmittedRequest,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final canUpgrade = (!isCurrentPlan || isCurrentExpired) &&
        !plan.isFree &&
        isPaymentReady &&
        !hasSubmittedRequest &&
        !isSubmitting;

    final priceLabel = plan.isFree
        ? 'Free'
        : '₹${plan.price % 1 == 0 ? plan.price.toInt() : plan.price.toStringAsFixed(2)}';

    return GlassCard(
      padding: const EdgeInsets.all(16),
      borderColor: isCurrentPlan && !isCurrentExpired
          ? AppColors.primary
          : AppColors.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(plan.name, style: AppTypography.titleMedium),
                        if (isCurrentPlan) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: isCurrentExpired
                                  ? AppColors.dangerSoft
                                  : AppColors.primarySoft,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                            ),
                            child: Text(
                              isCurrentExpired ? 'Expired' : 'Current Plan',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: isCurrentExpired
                                    ? AppColors.danger
                                    : AppColors.primaryDark,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (plan.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(plan.description, style: AppTypography.bodySmall),
                    ],
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    priceLabel,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryDark,
                    ),
                  ),
                  if (!plan.isFree)
                    Text(
                      '/ ${plan.billingDuration}',
                      style: AppTypography.labelSmall,
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _LimitPill(
                icon: Icons.people_outline_rounded,
                text: '${plan.studentLimit} Students',
              ),
              _LimitPill(
                icon: Icons.assignment_outlined,
                text: '${plan.monthlyExamLimit} Exams / month',
              ),
            ],
          ),
          if (plan.features.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...plan.features.map(
              (f) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: AppColors.success,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        f,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.text,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (!plan.isFree) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryDark,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: AppColors.surfaceAlt,
                  disabledForegroundColor: AppColors.textMuted,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: canUpgrade ? onSelect : null,
                child: Text(
                  isCurrentPlan && !isCurrentExpired
                      ? 'Active Plan'
                      : (isCurrentExpired
                          ? 'Renew ${plan.name}'
                          : (hasSubmittedRequest
                              ? 'Verification Pending'
                              : 'Select ${plan.name}')),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LimitPill extends StatelessWidget {
  final IconData icon;
  final String text;

  const _LimitPill({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppColors.primaryDark),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.text,
            ),
          ),
        ],
      ),
    );
  }
}

/// Displays Section D: Payment History Item.
class PaymentHistoryTile extends StatelessWidget {
  final MembershipRequest request;
  final VoidCallback? onResumePending;

  const PaymentHistoryTile({
    super.key,
    required this.request,
    this.onResumePending,
  });

  @override
  Widget build(BuildContext context) {
    final (bg, fg, label) = switch (request.status) {
      MembershipRequestStatus.approved => (
          AppColors.successSoft,
          AppColors.success,
          'Approved',
        ),
      MembershipRequestStatus.rejected => (
          AppColors.dangerSoft,
          AppColors.danger,
          'Rejected',
        ),
      MembershipRequestStatus.submitted => (
          AppColors.warningSoft,
          AppColors.warning,
          'Submitted (Pending Verification)',
        ),
      _ => (
          AppColors.secondarySoft,
          AppColors.secondaryDark,
          'Pending Payment',
        ),
    };

    final dateText = request.createdAt != null
        ? DateFormat('dd MMM yyyy, hh:mm a').format(request.createdAt!)
        : 'Just now';

    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${request.planName} • ₹${request.amount % 1 == 0 ? request.amount.toInt() : request.amount.toStringAsFixed(2)}',
                  style: AppTypography.titleMedium,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text('Ref: ${request.paymentReference}', style: AppTypography.bodySmall),
          if (request.utrNumber != null)
            Text('UTR: ${request.utrNumber}', style: AppTypography.bodySmall),
          Text('Requested: $dateText', style: AppTypography.labelSmall),
          if (request.isRejected && request.rejectionReason != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.dangerSoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Rejection reason: ${request.rejectionReason}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.danger,
                ),
              ),
            ),
          ],
          if (request.isPendingPayment && onResumePending != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onResumePending,
                icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                label: const Text('Complete Payment & Submit UTR'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
