import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:test_nest/core/utils/custom_snackbar.dart';
import 'package:test_nest/core/utils/theme/theme.dart';
import 'package:test_nest/core/widgets/glass_ui.dart';

import '../controllers/membership_controller.dart';
import '../services/payment_request_service.dart';

/// Section C & E: Manual UPI Payment & UTR Submission Screen.
class MembershipPaymentScreen extends StatefulWidget {
  const MembershipPaymentScreen({super.key});

  @override
  State<MembershipPaymentScreen> createState() =>
      _MembershipPaymentScreenState();
}

class _MembershipPaymentScreenState extends State<MembershipPaymentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _utrController = TextEditingController();

  @override
  void dispose() {
    _utrController.dispose();
    super.dispose();
  }

  Future<void> _submitUtr() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final controller = context.read<MembershipController>();
    final ok = await controller.submitUtr(_utrController.text);
    if (!mounted) return;

    if (ok) {
      CustomSnackbar.showSuccess(
        context: context,
        title: 'Payment Submitted',
        message:
            'Payment submitted successfully. Your membership will be activated after verification.',
      );
      Get.back();
    } else {
      CustomSnackbar.showError(
        context: context,
        title: 'Submission Failed',
        message: controller.errorMessage ?? 'Could not submit payment UTR.',
      );
    }
  }

  void _copyToClipboard(String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    CustomSnackbar.showSuccess(
      context: context,
      title: 'Copied',
      message: '$label copied to clipboard.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Manual UPI Payment'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.text,
        elevation: 0,
      ),
      body: Consumer<MembershipController>(
        builder: (context, controller, _) {
          final req = controller.activePaymentRequest;
          final config = controller.config;

          if (req == null) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(AppSpacing.xl),
                child: Text(
                  'No active payment request selected. Please return to Membership and select a plan.',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyMedium,
                ),
              ),
            );
          }

          if (config == null || !config.isReadyForPayment) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: GlassCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(
                        Icons.payments_outlined,
                        size: 40,
                        color: AppColors.warning,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'UPI Payments Unavailable',
                        style: AppTypography.titleMedium,
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Payment configuration is missing or disabled. Please check back later.',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          final amountStr = req.amount % 1 == 0
              ? req.amount.toInt().toString()
              : req.amount.toStringAsFixed(2);

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              // Plan & Exact Amount Summary
              GlassCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'SELECTED PLAN',
                                style: AppTypography.labelSmall,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                req.planName,
                                style: AppTypography.titleLarge,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '₹$amountStr',
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceAlt,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Text(
                            'Ref ID: ',
                            style: AppTypography.labelSmall,
                          ),
                          Expanded(
                            child: Text(
                              req.paymentReference,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.text,
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.copy_rounded, size: 16),
                            onPressed: () => _copyToClipboard(
                              'Reference ID',
                              req.paymentReference,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // UPI QR & Payee Details
              GlassCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    const Text(
                      'Scan & Pay via Any UPI App',
                      style: AppTypography.titleMedium,
                    ),
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.network(
                        config.qrImageUrl,
                        height: 220,
                        width: 220,
                        fit: BoxFit.contain,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return const SizedBox(
                            height: 220,
                            width: 220,
                            child: Center(child: CircularProgressIndicator()),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) => Container(
                          height: 180,
                          width: 220,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceAlt,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.all(12),
                            child: Text(
                              'Could not load QR image. You can still pay using the UPI ID below.',
                              textAlign: TextAlign.center,
                              style: AppTypography.bodySmall,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _DetailRow(
                      label: 'Payee Name',
                      value: config.payeeName,
                    ),
                    const SizedBox(height: 8),
                    _DetailRow(
                      label: 'UPI ID',
                      value: config.upiId,
                      trailing: IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Copy UPI ID',
                        icon: const Icon(
                          Icons.copy_rounded,
                          size: 18,
                          color: AppColors.primaryDark,
                        ),
                        onPressed: () =>
                            _copyToClipboard('UPI ID', config.upiId),
                      ),
                    ),
                    if (config.paymentInstructions.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          config.paymentInstructions,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.text,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // UTR Submission Form
              GlassCard(
                padding: const EdgeInsets.all(18),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Submit Transaction Reference (UTR)',
                        style: AppTypography.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'After paying the exact amount in your UPI app, enter the 12-digit UTR / transaction reference below. Your plan activates once verified by an administrator.',
                        style: AppTypography.bodySmall,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _utrController,
                        textCapitalization: TextCapitalization.characters,
                        decoration: InputDecoration(
                          labelText: 'UTR / Transaction Reference',
                          hintText: 'e.g., 412345678901',
                          filled: true,
                          fillColor: AppColors.surfaceAlt,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        validator: PaymentRequestService.validateUtr,
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryDark,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed:
                              controller.isSubmitting ? null : _submitUtr,
                          child: controller.isSubmitting
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Submit Payment for Verification',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final Widget? trailing;

  const _DetailRow({
    required this.label,
    required this.value,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Text('$label: ', style: AppTypography.labelSmall),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.text,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
