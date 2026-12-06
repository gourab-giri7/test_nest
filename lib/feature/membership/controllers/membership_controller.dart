import 'package:flutter/material.dart';

import '../models/membership_config.dart';
import '../models/membership_plan.dart';
import '../models/membership_request.dart';
import '../models/membership_subscription.dart';
import '../models/quota_status.dart';
import '../repositories/membership_repository.dart';
import '../services/payment_request_service.dart';
import '../services/quota_validation_service.dart';

/// ChangeNotifier managing Membership plans, organization subscription,
/// usage quotas, manual UPI payment requests, and payment history.
class MembershipController extends ChangeNotifier {
  final MembershipRepository _repository;
  final QuotaValidationService _quotaService;
  final PaymentRequestService _paymentService;

  MembershipController({
    MembershipRepository? repository,
    QuotaValidationService? quotaService,
    PaymentRequestService? paymentService,
  })  : _repository = repository ?? MembershipRepository(),
        _quotaService = quotaService ?? QuotaValidationService(),
        _paymentService = paymentService ?? PaymentRequestService();

  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  String? _submissionSuccessMessage;

  String _orgId = '';
  String _ownerId = '';

  List<MembershipPlan> _plans = const [];
  MembershipConfig? _config;
  MembershipUsageSnapshot? _usage;
  List<MembershipRequest> _requests = const [];

  MembershipPlan? _selectedPlan;
  MembershipRequest? _activePaymentRequest;

  // ── Getters ──────────────────────────────────────────────────────────────
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  String? get submissionSuccessMessage => _submissionSuccessMessage;

  String get orgId => _orgId;
  String get ownerId => _ownerId;

  List<MembershipPlan> get plans => List.unmodifiable(_plans);
  MembershipConfig? get config => _config;
  MembershipUsageSnapshot? get usage => _usage;
  MembershipSubscription? get subscription => _usage?.subscription;
  List<MembershipRequest> get requests => List.unmodifiable(_requests);

  MembershipPlan? get selectedPlan => _selectedPlan;
  MembershipRequest? get activePaymentRequest => _activePaymentRequest;

  bool get hasPlansConfigError => !_isLoading && _plans.isEmpty && _errorMessage == null;
  bool get isPaymentReady => _config != null && _config!.isReadyForPayment;
  bool get hasSubmittedRequest => _requests.any((r) => r.isSubmitted);

  /// Loads plans, payment config, effective subscription, usage, and payment history.
  Future<void> loadMembership({
    required String orgId,
    required String ownerId,
  }) async {
    final cleanOrgId = orgId.trim();
    final cleanOwnerId = ownerId.trim();
    if (cleanOrgId.isEmpty) {
      _errorMessage = 'Organization context is missing.';
      notifyListeners();
      return;
    }

    _orgId = cleanOrgId;
    _ownerId = cleanOwnerId;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait<dynamic>([
        _repository.fetchPlans(),
        _repository.fetchConfig(),
        _quotaService.getUsageSnapshot(cleanOrgId),
        _repository.fetchRequestsForOrg(cleanOrgId),
      ]);

      _plans = results[0] as List<MembershipPlan>;
      _config = results[1] as MembershipConfig?;
      _usage = results[2] as MembershipUsageSnapshot;
      _requests = results[3] as List<MembershipRequest>;
    } catch (e) {
      _errorMessage = 'Failed to load membership data: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Selects a plan and prepares/reuses a `pending_payment` request.
  /// Returns the prepared [MembershipRequest] or `null` if blocked.
  Future<MembershipRequest?> startUpgradeForPlan(MembershipPlan plan) async {
    if (_orgId.isEmpty || _ownerId.isEmpty) {
      _errorMessage = 'Owner or organization session is missing.';
      notifyListeners();
      return null;
    }

    _isSubmitting = true;
    _errorMessage = null;
    _submissionSuccessMessage = null;
    notifyListeners();

    try {
      final request = await _paymentService.initiatePaymentRequest(
        organizationId: _orgId,
        ownerId: _ownerId,
        plan: plan,
        config: _config,
        existingRequests: _requests,
      );
      _selectedPlan = plan;
      _activePaymentRequest = request;
      _requests = await _repository.fetchRequestsForOrg(_orgId);
      return request;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Bad state: ', '');
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Submits the UTR for the active payment request.
  /// Returns `true` on success; sets `_submissionSuccessMessage`.
  Future<bool> submitUtr(String utrNumber) async {
    final req = _activePaymentRequest;
    if (req == null) {
      _errorMessage = 'No active payment request found.';
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    _errorMessage = null;
    _submissionSuccessMessage = null;
    notifyListeners();

    try {
      await _paymentService.submitPaymentUtr(
        request: req,
        utrNumber: utrNumber,
        config: _config,
      );
      _requests = await _repository.fetchRequestsForOrg(_orgId);
      _activePaymentRequest = null;
      _submissionSuccessMessage =
          'Payment submitted successfully. Your membership will be activated after verification.';
      return true;
    } catch (e) {
      _errorMessage = e
          .toString()
          .replaceFirst('Bad state: ', '')
          .replaceFirst('Invalid argument(s): ', '');
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  void resumePendingRequest(
    MembershipRequest request,
    MembershipPlan? matchingPlan,
  ) {
    _activePaymentRequest = request;
    _selectedPlan = matchingPlan;
    _errorMessage = null;
    _submissionSuccessMessage = null;
    notifyListeners();
  }

  void clearMessages() {
    _errorMessage = null;
    _submissionSuccessMessage = null;
    notifyListeners();
  }
}
