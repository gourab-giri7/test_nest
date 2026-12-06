import 'dart:math';

import '../models/membership_config.dart';
import '../models/membership_plan.dart';
import '../models/membership_request.dart';
import '../repositories/membership_repository.dart';

/// Handles manual UPI payment request creation, UTR validation,
/// and duplicate submission prevention.
class PaymentRequestService {
  final MembershipRepository _repository;

  PaymentRequestService({MembershipRepository? repository})
      : _repository = repository ?? MembershipRepository();

  static final RegExp _utrRegex = RegExp(r'^[A-Za-z0-9]{8,26}$');

  /// Validates a UPI UTR / transaction reference string.
  /// Returns `null` if valid, or a user-facing error message if invalid.
  static String? validateUtr(String? value) {
    final cleaned = (value ?? '').trim();
    if (cleaned.isEmpty) {
      return 'Please enter the UPI UTR / Transaction Reference number.';
    }
    if (!_utrRegex.hasMatch(cleaned)) {
      return 'Enter a valid 8–26 character alphanumeric UTR reference.';
    }
    return null;
  }

  /// Generates a unique payment reference ID for the organization.
  static String generatePaymentReference(String orgId) {
    final now = DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase();
    final orgPrefix = orgId.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    final tag = (orgPrefix.length >= 4 ? orgPrefix.substring(0, 4) : orgPrefix.padRight(4, 'X')).toUpperCase();
    final rand = (Random().nextInt(9000) + 1000).toString();
    return 'TN-$tag-$now-$rand';
  }

  /// Initiates or reuses a `pending_payment` request for [plan].
  ///
  /// - Blocks if UPI payments are disabled or QR config is invalid.
  /// - Blocks if the organization already has a `submitted` request awaiting
  ///   administrator verification (prevents duplicate submissions).
  /// - Reuses an existing `pending_payment` request for the same plan & amount
  ///   if one already exists.
  Future<MembershipRequest> initiatePaymentRequest({
    required String organizationId,
    required String ownerId,
    required MembershipPlan plan,
    required MembershipConfig? config,
    required List<MembershipRequest> existingRequests,
  }) async {
    if (config == null || !config.isReadyForPayment) {
      throw StateError(
        'UPI payments are currently unavailable or not configured. Please try again later.',
      );
    }

    if (plan.isFree) {
      throw StateError('Free plan does not require a manual UPI payment.');
    }

    final hasSubmittedPendingReview = existingRequests.any((r) => r.isSubmitted);
    if (hasSubmittedPendingReview) {
      throw StateError(
        'You already have a payment request awaiting verification. Please wait for review before submitting another.',
      );
    }

    final existingPending = existingRequests.where(
      (r) =>
          r.isPendingPayment &&
          r.planId == plan.planId &&
          r.amount == plan.price,
    );
    if (existingPending.isNotEmpty) {
      return existingPending.first;
    }

    final reference = generatePaymentReference(organizationId);
    return _repository.createPaymentRequest(
      organizationId: organizationId,
      ownerId: ownerId,
      plan: plan,
      paymentReference: reference,
    );
  }

  /// Validates and submits a UTR for a `pending_payment` request.
  /// Never activates the subscription on the client.
  Future<void> submitPaymentUtr({
    required MembershipRequest request,
    required String utrNumber,
    required MembershipConfig? config,
  }) async {
    if (config == null || !config.isReadyForPayment) {
      throw StateError(
        'UPI payments are currently disabled or misconfigured.',
      );
    }

    if (!request.isPendingPayment) {
      throw StateError(
        'This payment request has already been ${request.status}.',
      );
    }

    final validationError = validateUtr(utrNumber);
    if (validationError != null) {
      throw ArgumentError(validationError);
    }

    await _repository.submitUtr(
      requestId: request.id,
      organizationId: request.organizationId,
      ownerId: request.ownerId,
      utrNumber: utrNumber.trim(),
    );
  }
}
