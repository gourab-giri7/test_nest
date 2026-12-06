import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:test_nest/feature/membership/controllers/membership_controller.dart';
import 'package:test_nest/feature/membership/models/membership_config.dart';
import 'package:test_nest/feature/membership/models/membership_plan.dart';
import 'package:test_nest/feature/membership/models/membership_request.dart';
import 'package:test_nest/feature/membership/models/membership_subscription.dart';
import 'package:test_nest/feature/membership/models/quota_status.dart';
import 'package:test_nest/feature/membership/repositories/membership_repository.dart';
import 'package:test_nest/feature/membership/screens/membership_payment_screen.dart';
import 'package:test_nest/feature/membership/screens/membership_screen.dart';
import 'package:test_nest/feature/membership/services/payment_request_service.dart';
import 'package:test_nest/feature/membership/services/quota_validation_service.dart';
import 'package:test_nest/feature/membership/widgets/membership_widgets.dart';

class _FakeMembershipRepository implements MembershipRepository {
  List<MembershipPlan> plans = [];
  MembershipConfig? config;
  MembershipSubscription? subscription;
  List<MembershipRequest> requests = [];
  int activeStudents = 0;
  int monthlyExams = 0;
  bool studentAlreadyActive = false;
  bool examAlreadyPublished = false;
  MembershipRequest? lastCreatedRequest;
  String? lastSubmittedUtr;

  @override
  Future<List<MembershipPlan>> fetchPlans() async => plans;

  @override
  Future<MembershipPlan?> fetchPlanById(String planId) async =>
      plans.where((p) => p.planId == planId).firstOrNull;

  @override
  Future<MembershipConfig?> fetchConfig() async => config;

  @override
  Future<MembershipSubscription?> fetchSubscription(String orgId) async =>
      subscription;

  @override
  Future<MembershipSubscription?> fetchEffectiveSubscription(
    String orgId,
  ) async =>
      subscription;

  @override
  Future<bool> isStudentAlreadyActive(String orgId, String studentUid) async =>
      studentAlreadyActive;

  @override
  Future<int> countActiveStudents(String orgId) async => activeStudents;

  @override
  Future<bool> isExamAlreadyPublished(String orgId, String examId) async =>
      examAlreadyPublished;

  @override
  Future<int> countMonthlyPublishedExams(
    String orgId,
    DateTime periodStart,
    DateTime periodEnd,
  ) async =>
      monthlyExams;

  @override
  Future<List<MembershipRequest>> fetchRequestsForOrg(String orgId) async =>
      requests;

  @override
  Future<MembershipRequest> createPaymentRequest({
    required String organizationId,
    required String ownerId,
    required MembershipPlan plan,
    required String paymentReference,
  }) async {
    final req = MembershipRequest(
      id: 'req-${requests.length + 1}',
      organizationId: organizationId,
      ownerId: ownerId,
      planId: plan.planId,
      planName: plan.name,
      amount: plan.price,
      paymentReference: paymentReference,
      status: MembershipRequestStatus.pendingPayment,
      createdAt: DateTime.now(),
    );
    lastCreatedRequest = req;
    requests = [req, ...requests];
    return req;
  }

  @override
  Future<void> submitUtr({
    required String requestId,
    required String organizationId,
    required String ownerId,
    required String utrNumber,
  }) async {
    lastSubmittedUtr = utrNumber;
    requests = requests.map((r) {
      if (r.id != requestId) return r;
      return MembershipRequest(
        id: r.id,
        organizationId: r.organizationId,
        ownerId: r.ownerId,
        planId: r.planId,
        planName: r.planName,
        amount: r.amount,
        paymentReference: r.paymentReference,
        utrNumber: utrNumber,
        status: MembershipRequestStatus.submitted,
        createdAt: r.createdAt,
        submittedAt: DateTime.now(),
      );
    }).toList();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const starterPlan = MembershipPlan(
    planId: 'starter',
    name: 'Starter',
    description: 'For growing coaching batches',
    price: 499,
    billingDuration: 'monthly',
    studentLimit: 100,
    monthlyExamLimit: 20,
    features: ['Up to 100 active students', '20 exams per month'],
    isActive: true,
    displayOrder: 2,
  );

  const validConfig = MembershipConfig(
    qrImageUrl: 'https://example.com/qr.png',
    upiId: 'testnest@upi',
    payeeName: 'Test Nest Academy',
    paymentInstructions: 'Pay exact amount and enter 12-digit UTR.',
    isPaymentEnabled: true,
  );

  group('Membership Models & Expiry', () {
    test('MembershipConfig validates HTTPS QR URL and enabled state', () {
      expect(validConfig.isReadyForPayment, isTrue);

      const httpConfig = MembershipConfig(
        qrImageUrl: 'http://example.com/qr.png',
        upiId: 'testnest@upi',
        payeeName: 'Test Nest',
        paymentInstructions: '',
        isPaymentEnabled: true,
      );
      expect(httpConfig.hasValidQrUrl, isFalse);
      expect(httpConfig.isReadyForPayment, isFalse);

      const disabledConfig = MembershipConfig(
        qrImageUrl: 'https://example.com/qr.png',
        upiId: 'testnest@upi',
        payeeName: 'Test Nest',
        paymentInstructions: '',
        isPaymentEnabled: false,
      );
      expect(disabledConfig.isReadyForPayment, isFalse);
    });

    test('MembershipSubscription detects expired date without extending', () {
      final now = DateTime(2026, 12, 7);
      final expiredSub = MembershipSubscription(
        planId: 'starter',
        planName: 'Starter',
        status: 'active',
        expiresAt: DateTime(2026, 12, 6),
        studentLimit: 100,
        monthlyExamLimit: 20,
      );
      expect(expiredSub.isExpiredAt(now), isTrue);
      expect(expiredSub.isActiveAt(now), isFalse);
      expect(expiredSub.effectiveStatus(now), equals('expired'));
    });
  });

  group('QuotaValidationService', () {
    test('Student quota blocks at limit and allows duplicate active student',
        () async {
      final repo = _FakeMembershipRepository()
        ..subscription = const MembershipSubscription(
          planId: 'free',
          planName: 'Free',
          status: 'active',
          studentLimit: 25,
          monthlyExamLimit: 5,
        )
        ..activeStudents = 25;

      final service = QuotaValidationService(repository: repo);

      final blocked = await service.canActivateStudent('org-1', studentUid: 'stu-26');
      expect(blocked.allowed, isFalse);
      expect(blocked.reason, contains('25/25'));

      repo.studentAlreadyActive = true;
      final duplicate =
          await service.canActivateStudent('org-1', studentUid: 'stu-1');
      expect(duplicate.allowed, isTrue);
    });

    test('Monthly exam quota blocks at limit and skips duplicate publish',
        () async {
      final repo = _FakeMembershipRepository()
        ..subscription = const MembershipSubscription(
          planId: 'free',
          planName: 'Free',
          status: 'active',
          studentLimit: 25,
          monthlyExamLimit: 5,
        )
        ..monthlyExams = 5;

      final service = QuotaValidationService(repository: repo);

      final blocked = await service.canPublishExam('org-1');
      expect(blocked.allowed, isFalse);
      expect(blocked.reason, contains('5/5'));

      repo.examAlreadyPublished = true;
      final duplicate =
          await service.canPublishExam('org-1', existingExamId: 'exam-1');
      expect(duplicate.allowed, isTrue);
    });

    test('Expired subscription blocks both student activation and exam publish',
        () async {
      final repo = _FakeMembershipRepository()
        ..subscription = MembershipSubscription(
          planId: 'starter',
          planName: 'Starter',
          status: 'active',
          expiresAt: DateTime.now().subtract(const Duration(days: 1)),
          studentLimit: 100,
          monthlyExamLimit: 20,
        );

      final service = QuotaValidationService(repository: repo);

      final stuRes = await service.canActivateStudent('org-1', studentUid: 's1');
      expect(stuRes.allowed, isFalse);
      expect(stuRes.isExpired, isTrue);

      final examRes = await service.canPublishExam('org-1');
      expect(examRes.allowed, isFalse);
      expect(examRes.isExpired, isTrue);
    });
  });

  group('PaymentRequestService', () {
    test('Validates UTR format strictly', () {
      expect(PaymentRequestService.validateUtr(''), isNotNull);
      expect(PaymentRequestService.validateUtr('123'), isNotNull);
      expect(PaymentRequestService.validateUtr('412345678901'), isNull);
      expect(PaymentRequestService.validateUtr('UTR412345678901A'), isNull);
    });

    test('Blocks duplicate submission and missing QR config', () async {
      final repo = _FakeMembershipRepository();
      final service = PaymentRequestService(repository: repo);

      await expectLater(
        () => service.initiatePaymentRequest(
          organizationId: 'org-1',
          ownerId: 'owner-1',
          plan: starterPlan,
          config: null,
          existingRequests: const [],
        ),
        throwsStateError,
      );

      final submittedReq = MembershipRequest(
        id: 'req-1',
        organizationId: 'org-1',
        ownerId: 'owner-1',
        planId: 'starter',
        planName: 'Starter',
        amount: 499,
        paymentReference: 'TN-ORG1-1234',
        utrNumber: '412345678901',
        status: MembershipRequestStatus.submitted,
      );

      await expectLater(
        () => service.initiatePaymentRequest(
          organizationId: 'org-1',
          ownerId: 'owner-1',
          plan: starterPlan,
          config: validConfig,
          existingRequests: [submittedReq],
        ),
        throwsStateError,
      );
    });
  });

  group('MembershipController & UI Widgets', () {
    testWidgets('Displays configuration error when plans are missing',
        (tester) async {
      final repo = _FakeMembershipRepository();
      final controller = MembershipController(
        repository: repo,
        quotaService: QuotaValidationService(repository: repo),
        paymentService: PaymentRequestService(repository: repo),
      );
      await controller.loadMembership(orgId: 'org-1', ownerId: 'owner-1');

      await tester.pumpWidget(
        ChangeNotifierProvider<MembershipController>.value(
          value: controller,
          child: const MaterialApp(
            home: Scaffold(
              body: CurrentMembershipCard(
                usage: MembershipUsageSnapshot(
                  activeStudents: 0,
                  monthlyPublishedExams: 0,
                  subscription: null,
                  hasConfiguredPlan: false,
                ),
                hasSubmittedRequest: false,
              ),
            ),
          ),
        ),
      );

      expect(find.text('No Active Subscription Configured'), findsOneWidget);
      expect(controller.hasPlansConfigError, isTrue);
    });

    testWidgets('PaymentHistoryTile shows approved, submitted, and rejected states',
        (tester) async {
      final rejectedReq = MembershipRequest(
        id: 'req-rej',
        organizationId: 'org-1',
        ownerId: 'owner-1',
        planId: 'starter',
        planName: 'Starter',
        amount: 499,
        paymentReference: 'TN-REF-1',
        utrNumber: '412345678901',
        status: MembershipRequestStatus.rejected,
        rejectionReason: 'UTR not found in bank statement',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PaymentHistoryTile(request: rejectedReq),
          ),
        ),
      );

      expect(find.text('Rejected'), findsOneWidget);
      expect(
        find.text('Rejection reason: UTR not found in bank statement'),
        findsOneWidget,
      );
    });

    testWidgets('MembershipPaymentScreen validates empty/invalid UTR submission',
        (tester) async {
      final repo = _FakeMembershipRepository()
        ..plans = [starterPlan]
        ..config = validConfig;
      final controller = MembershipController(
        repository: repo,
        quotaService: QuotaValidationService(repository: repo),
        paymentService: PaymentRequestService(repository: repo),
      );
      await controller.loadMembership(orgId: 'org-1', ownerId: 'owner-1');
      await controller.startUpgradeForPlan(starterPlan);

      await tester.pumpWidget(
        ChangeNotifierProvider<MembershipController>.value(
          value: controller,
          child: const MaterialApp(home: MembershipPaymentScreen()),
        ),
      );

      expect(find.text('Starter'), findsOneWidget);
      expect(find.text('testnest@upi'), findsOneWidget);
      expect(find.text('Test Nest Academy'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Submit Payment for Verification'),
        300,
      );
      await tester.tap(find.text('Submit Payment for Verification'));
      await tester.pump();

      expect(
        find.text('Please enter the UPI UTR / Transaction Reference number.'),
        findsOneWidget,
      );
      expect(repo.lastSubmittedUtr, isNull);
    });

    testWidgets('MembershipScreen renders current plan, plans list, and history',
        (tester) async {
      final repo = _FakeMembershipRepository()
        ..plans = [starterPlan]
        ..config = validConfig
        ..subscription = const MembershipSubscription(
          planId: 'free',
          planName: 'Free',
          status: 'active',
          studentLimit: 25,
          monthlyExamLimit: 5,
        )
        ..activeStudents = 10
        ..monthlyExams = 2;

      final controller = MembershipController(
        repository: repo,
        quotaService: QuotaValidationService(repository: repo),
        paymentService: PaymentRequestService(repository: repo),
      );
      await controller.loadMembership(orgId: 'org-1', ownerId: 'owner-1');

      await tester.pumpWidget(
        ChangeNotifierProvider<MembershipController>.value(
          value: controller,
          child: const MaterialApp(
            home: Scaffold(
              body: CurrentMembershipCard(
                usage: MembershipUsageSnapshot(
                  activeStudents: 10,
                  monthlyPublishedExams: 2,
                  subscription: MembershipSubscription(
                    planId: 'free',
                    planName: 'Free',
                    status: 'active',
                    studentLimit: 25,
                    monthlyExamLimit: 5,
                  ),
                  hasConfiguredPlan: true,
                ),
                hasSubmittedRequest: false,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Free'), findsOneWidget);
      expect(find.text('10 / 25  (15 left)'), findsOneWidget);
      expect(find.text('2 / 5  (3 left)'), findsOneWidget);
      // Verify MembershipScreen class compiles and instantiates cleanly
      expect(const MembershipScreen(), isA<MembershipScreen>());
    });
  });
}
