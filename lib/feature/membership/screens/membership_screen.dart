import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:test_nest/core/context/active_tenant_context.dart';
import 'package:test_nest/core/utils/custom_snackbar.dart';
import 'package:test_nest/core/utils/theme/theme.dart';
import 'package:test_nest/core/widgets/glass_ui.dart';
import 'package:test_nest/routes/app_routes.dart';

import '../controllers/membership_controller.dart';
import '../models/membership_plan.dart';
import '../widgets/membership_widgets.dart';

/// Owner Membership & Subscription Management Screen.
/// Sections:
/// A. Current Membership
/// B. Available Plans
/// C. Payment Screen (navigates to [MembershipPaymentScreen])
/// D. Payment History
/// E. Pending Verification banner
class MembershipScreen extends StatefulWidget {
  const MembershipScreen({super.key});

  @override
  State<MembershipScreen> createState() => _MembershipScreenState();
}

class _MembershipScreenState extends State<MembershipScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _load();
    });
  }

  Future<void> _load() async {
    final tenantCtx = context.read<ActiveTenantContext>();
    final ownerId =
        FirebaseAuth.instance.currentUser?.uid ?? tenantCtx.currentUid ?? '';
    await context.read<MembershipController>().loadMembership(
          orgId: tenantCtx.activeOrgId,
          ownerId: ownerId,
        );
  }

  Future<void> _onSelectPlan(MembershipPlan plan) async {
    final controller = context.read<MembershipController>();
    final req = await controller.startUpgradeForPlan(plan);
    if (!mounted) return;
    if (req == null) {
      CustomSnackbar.showError(
        context: context,
        title: 'Cannot Proceed',
        message: controller.errorMessage ?? 'Unable to start payment request.',
      );
      return;
    }
    Get.toNamed(AppRoutes.membershipPayment);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Membership & Plans'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.text,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _load,
          ),
        ],
      ),
      body: Consumer<MembershipController>(
        builder: (context, controller, _) {
          if (controller.isLoading && controller.usage == null) {
            return const Center(child: CircularProgressIndicator());
          }

          return RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                if (controller.errorMessage != null) ...[
                  _ErrorBanner(message: controller.errorMessage!),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (controller.submissionSuccessMessage != null) ...[
                  _SuccessBanner(
                    message: controller.submissionSuccessMessage!,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                // Section A: Current Membership
                CurrentMembershipCard(
                  usage: controller.usage,
                  hasSubmittedRequest: controller.hasSubmittedRequest,
                ),
                const SizedBox(height: AppSpacing.xl),

                // Payment config notice if disabled/missing
                if (!controller.isPaymentReady) ...[
                  _ConfigWarningBanner(
                    message: controller.config == null
                        ? 'Manual UPI payment configuration is not yet set up in Firestore (membershipConfig/current). Upgrades are temporarily unavailable.'
                        : (!controller.config!.isPaymentEnabled
                            ? 'UPI payments are currently disabled by the administrator.'
                            : 'UPI QR configuration is incomplete. Please contact support.'),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],

                // Section B: Available Plans
                const GlassSectionHeader(
                  title: 'Available Plans',
                  subtitle: 'Choose a plan that fits your institute size',
                ),
                const SizedBox(height: AppSpacing.sm),

                if (controller.hasPlansConfigError)
                  const _ConfigErrorCard(
                    title: 'Plans Configuration Unavailable',
                    message:
                        'Membership plans could not be loaded from Firestore (membershipPlans/{planId}). Please configure plans in Firebase Console.',
                  )
                else
                  ...controller.plans.map((plan) {
                    final currentSub = controller.subscription;
                    final isCurrent = currentSub != null &&
                        currentSub.planId == plan.planId;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: MembershipPlanCard(
                        plan: plan,
                        isCurrentPlan: isCurrent,
                        isCurrentExpired:
                            isCurrent && (currentSub.isExpired),
                        isPaymentReady: controller.isPaymentReady,
                        isSubmitting: controller.isSubmitting,
                        hasSubmittedRequest: controller.hasSubmittedRequest,
                        onSelect: () => _onSelectPlan(plan),
                      ),
                    );
                  }),

                const SizedBox(height: AppSpacing.xl),

                // Section D: Payment History
                const GlassSectionHeader(
                  title: 'Payment History',
                  subtitle: 'Manual UPI payment requests & verification status',
                ),
                const SizedBox(height: AppSpacing.sm),

                if (controller.requests.isEmpty)
                  GlassCard(
                    padding: const EdgeInsets.all(18),
                    child: const Center(
                      child: Text(
                        'No payment requests submitted yet.',
                        style: AppTypography.bodySmall,
                      ),
                    ),
                  )
                else
                  ...controller.requests.map((req) {
                    final matchingPlan = controller.plans
                        .where((p) => p.planId == req.planId)
                        .firstOrNull;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: PaymentHistoryTile(
                        request: req,
                        onResumePending: req.isPendingPayment &&
                                controller.isPaymentReady
                            ? () {
                                controller.resumePendingRequest(
                                  req,
                                  matchingPlan,
                                );
                                Get.toNamed(AppRoutes.membershipPayment);
                              }
                            : null,
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.dangerSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.danger, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.danger,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SuccessBanner extends StatelessWidget {
  final String message;
  const _SuccessBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.successSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle_outline,
              color: AppColors.success, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.success,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConfigWarningBanner extends StatelessWidget {
  final String message;
  const _ConfigWarningBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded,
              color: AppColors.warning, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.warning,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConfigErrorCard extends StatelessWidget {
  final String title;
  final String message;
  const _ConfigErrorCard({required this.title, required this.message});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(18),
      borderColor: AppColors.danger.withValues(alpha: 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.settings_suggest_outlined,
                  color: AppColors.danger),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title, style: AppTypography.titleMedium),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(message, style: AppTypography.bodySmall),
        ],
      ),
    );
  }
}
