import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/membership_config.dart';
import '../models/membership_plan.dart';
import '../models/membership_request.dart';
import '../models/membership_subscription.dart';

/// Firestore repository for Membership Plans, Config, Organization Subscriptions,
/// Manual UPI Payment Requests, Audit Logs, and Usage Counting.
class MembershipRepository {
  final FirebaseFirestore _firestore;

  MembershipRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _plansRef =>
      _firestore.collection('membershipPlans');

  DocumentReference<Map<String, dynamic>> get _configRef =>
      _firestore.collection('membershipConfig').doc('current');

  CollectionReference<Map<String, dynamic>> get _requestsRef =>
      _firestore.collection('membershipRequests');

  DocumentReference<Map<String, dynamic>> _subscriptionRef(String orgId) =>
      _firestore
          .collection('organizations')
          .doc(orgId)
          .collection('subscription')
          .doc('current');

  /// Fetches active membership plans from `membershipPlans/{planId}`,
  /// sorted by `displayOrder` ascending.
  Future<List<MembershipPlan>> fetchPlans() async {
    final snap = await _plansRef.get();
    final plans = snap.docs
        .map((doc) => MembershipPlan.fromJson(doc.data(), docId: doc.id))
        .where((p) => p.isActive && p.planId.isNotEmpty && p.name.isNotEmpty)
        .toList()
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
    return plans;
  }

  /// Fetches a single plan document by [planId].
  Future<MembershipPlan?> fetchPlanById(String planId) async {
    final cleanId = planId.trim();
    if (cleanId.isEmpty) return null;
    final doc = await _plansRef.doc(cleanId).get();
    if (!doc.exists || doc.data() == null) return null;
    return MembershipPlan.fromJson(doc.data()!, docId: doc.id);
  }

  /// Fetches dynamic UPI payment configuration from `membershipConfig/current`.
  Future<MembershipConfig?> fetchConfig() async {
    final doc = await _configRef.get();
    if (!doc.exists || doc.data() == null) return null;
    return MembershipConfig.fromJson(doc.data()!);
  }

  /// Fetches the explicit organization subscription at
  /// `organizations/{orgId}/subscription/current`.
  Future<MembershipSubscription?> fetchSubscription(String orgId) async {
    final cleanOrgId = orgId.trim();
    if (cleanOrgId.isEmpty) return null;
    final doc = await _subscriptionRef(cleanOrgId).get();
    if (!doc.exists || doc.data() == null) return null;
    return MembershipSubscription.fromJson(doc.data()!);
  }

  /// Resolves the effective subscription for [orgId]:
  /// 1. Explicit `organizations/{orgId}/subscription/current` if present.
  /// 2. Otherwise falls back to `membershipPlans/free` if configured in Firestore.
  /// Returns `null` if neither exists (configuration unavailable).
  Future<MembershipSubscription?> fetchEffectiveSubscription(
    String orgId,
  ) async {
    final explicit = await fetchSubscription(orgId);
    if (explicit != null) return explicit;

    final freePlan = await fetchPlanById('free');
    if (freePlan == null || !freePlan.isActive) return null;

    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    final monthEnd = DateTime(now.year, now.month + 1, 1);
    return MembershipSubscription(
      planId: freePlan.planId,
      planName: freePlan.name,
      status: 'active',
      studentLimit: freePlan.studentLimit,
      monthlyExamLimit: freePlan.monthlyExamLimit,
      currentPeriodStart: monthStart,
      currentPeriodEnd: monthEnd,
    );
  }

  /// Checks whether [studentUid] is already an active student in [orgId].
  Future<bool> isStudentAlreadyActive(String orgId, String studentUid) async {
    final cleanOrgId = orgId.trim();
    final cleanUid = studentUid.trim();
    if (cleanOrgId.isEmpty || cleanUid.isEmpty) return false;

    final studentDoc = await _firestore
        .collection('organizations')
        .doc(cleanOrgId)
        .collection('students')
        .doc(cleanUid)
        .get();
    if (studentDoc.exists && _isStudentDataActive(studentDoc.data())) {
      return true;
    }

    final memberDoc = await _firestore
        .collection('organizations')
        .doc(cleanOrgId)
        .collection('members')
        .doc(cleanUid)
        .get();
    if (memberDoc.exists) {
      final data = memberDoc.data() ?? const {};
      final role = (data['role'] ?? '').toString().toLowerCase();
      final status = (data['status'] ?? 'active').toString().toLowerCase();
      if (role == 'student' && status == 'active') {
        return true;
      }
    }
    return false;
  }

  /// Counts distinct active students belonging to [orgId].
  /// Pending join requests and rejected requests are never counted.
  Future<int> countActiveStudents(String orgId) async {
    final cleanOrgId = orgId.trim();
    if (cleanOrgId.isEmpty) return 0;

    final uniqueIds = <String>{};

    final orgStudentsSnap = await _firestore
        .collection('organizations')
        .doc(cleanOrgId)
        .collection('students')
        .get();

    for (final doc in orgStudentsSnap.docs) {
      final data = doc.data();
      if (!_isStudentDataActive(data)) continue;
      final key = (data['auth_uid'] ?? data['id'] ?? doc.id).toString().trim();
      if (key.isNotEmpty) uniqueIds.add(key);
    }

    // Also include active student members if not yet mirrored in `students`.
    final orgMembersSnap = await _firestore
        .collection('organizations')
        .doc(cleanOrgId)
        .collection('members')
        .where('role', isEqualTo: 'student')
        .get();

    for (final doc in orgMembersSnap.docs) {
      final data = doc.data();
      final status = (data['status'] ?? 'active').toString().toLowerCase();
      if (status == 'active') {
        uniqueIds.add(doc.id);
      }
    }

    // Fallback for independent single-teacher workspace where orgId == teacherUid.
    if (uniqueIds.isEmpty) {
      final legacyStudentsSnap = await _firestore
          .collection('user')
          .doc(cleanOrgId)
          .collection('students')
          .get();
      for (final doc in legacyStudentsSnap.docs) {
        final data = doc.data();
        if (!_isStudentDataActive(data)) continue;
        final key =
            (data['auth_uid'] ?? data['id'] ?? doc.id).toString().trim();
        if (key.isNotEmpty) uniqueIds.add(key);
      }
    }

    return uniqueIds.length;
  }

  bool _isStudentDataActive(Map<String, dynamic>? data) {
    if (data == null) return false;
    if (data['isActive'] == false || data['is_active'] == false) return false;
    final status = (data['status'] ?? 'active').toString().trim().toLowerCase();
    return status != 'removed' &&
        status != 'rejected' &&
        status != 'suspended' &&
        status != 'inactive';
  }

  /// Checks whether [examId] is already published (non-draft) in [orgId].
  Future<bool> isExamAlreadyPublished(String orgId, String examId) async {
    final cleanOrgId = orgId.trim();
    final cleanExamId = examId.trim();
    if (cleanOrgId.isEmpty || cleanExamId.isEmpty) return false;

    final orgExamDoc = await _firestore
        .collection('organizations')
        .doc(cleanOrgId)
        .collection('exams')
        .doc(cleanExamId)
        .get();
    if (orgExamDoc.exists) {
      return orgExamDoc.data()?['is_draft'] != true;
    }

    final teacherExamDoc = await _firestore
        .collection('user')
        .doc(cleanOrgId)
        .collection('exams')
        .doc(cleanExamId)
        .get();
    if (teacherExamDoc.exists) {
      return teacherExamDoc.data()?['is_draft'] != true;
    }

    return false;
  }

  /// Counts distinct published logical exams in [orgId] during
  /// `[periodStart, periodEnd)`. Drafts are excluded, and teacher/org copies
  /// are deduplicated by `exam_id`.
  Future<int> countMonthlyPublishedExams(
    String orgId,
    DateTime periodStart,
    DateTime periodEnd,
  ) async {
    final cleanOrgId = orgId.trim();
    if (cleanOrgId.isEmpty) return 0;

    final seenExamIds = <String>{};

    final orgExamsSnap = await _firestore
        .collection('organizations')
        .doc(cleanOrgId)
        .collection('exams')
        .get();

    for (final doc in orgExamsSnap.docs) {
      _collectPublishedExamIfInPeriod(
        docId: doc.id,
        data: doc.data(),
        periodStart: periodStart,
        periodEnd: periodEnd,
        seenExamIds: seenExamIds,
      );
    }

    // Fallback for independent workspace where exams live only under user/{uid}/exams
    if (orgExamsSnap.docs.isEmpty) {
      final legacyExamsSnap = await _firestore
          .collection('user')
          .doc(cleanOrgId)
          .collection('exams')
          .get();
      for (final doc in legacyExamsSnap.docs) {
        _collectPublishedExamIfInPeriod(
          docId: doc.id,
          data: doc.data(),
          periodStart: periodStart,
          periodEnd: periodEnd,
          seenExamIds: seenExamIds,
        );
      }
    }

    return seenExamIds.length;
  }

  void _collectPublishedExamIfInPeriod({
    required String docId,
    required Map<String, dynamic> data,
    required DateTime periodStart,
    required DateTime periodEnd,
    required Set<String> seenExamIds,
  }) {
    final rawDetails = data['exam_details'];
    final details = rawDetails is Map
        ? Map<String, dynamic>.from(rawDetails)
        : const <String, dynamic>{};

    final isDraft =
        data['is_draft'] == true || details['is_draft'] == true;
    if (isDraft) return;

    final logicalId = (data['exam_id'] ?? docId).toString().trim();
    if (logicalId.isEmpty || seenExamIds.contains(logicalId)) return;

    final effectiveTimestamp =
        _parseDate(data['published_at']) ??
        _parseDate(data['created_at']) ??
        _parseDate(details['exam_start']) ??
        _parseDate(data['exam_start']);

    if (effectiveTimestamp == null) {
      // If a legacy published exam lacks timestamps, count it in the current window
      // only if no timestamp exists at all.
      seenExamIds.add(logicalId);
      return;
    }

    if (!effectiveTimestamp.isBefore(periodStart) &&
        effectiveTimestamp.isBefore(periodEnd)) {
      seenExamIds.add(logicalId);
    }
  }

  /// Fetches payment request history for [orgId], newest first.
  /// Sorted client-side to avoid requiring composite Firestore indexes.
  Future<List<MembershipRequest>> fetchRequestsForOrg(String orgId) async {
    final cleanOrgId = orgId.trim();
    if (cleanOrgId.isEmpty) return [];

    final snap = await _requestsRef
        .where('organizationId', isEqualTo: cleanOrgId)
        .get();

    final list = snap.docs
        .map((doc) => MembershipRequest.fromJson(doc.data(), docId: doc.id))
        .toList()
      ..sort((a, b) {
        final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bDate.compareTo(aDate);
      });
    return list;
  }

  /// Creates a new `pending_payment` request document and an audit log entry.
  Future<MembershipRequest> createPaymentRequest({
    required String organizationId,
    required String ownerId,
    required MembershipPlan plan,
    required String paymentReference,
  }) async {
    final docRef = _requestsRef.doc();
    final payload = <String, dynamic>{
      'organizationId': organizationId,
      'ownerId': ownerId,
      'planId': plan.planId,
      'planName': plan.name,
      'amount': plan.price,
      'paymentReference': paymentReference,
      'utrNumber': '',
      'status': MembershipRequestStatus.pendingPayment,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    final batch = _firestore.batch();
    batch.set(docRef, payload);
    batch.set(docRef.collection('auditLogs').doc(), {
      'event': 'request_created',
      'organizationId': organizationId,
      'actorUid': ownerId,
      'planId': plan.planId,
      'amount': plan.price,
      'paymentReference': paymentReference,
      'status': MembershipRequestStatus.pendingPayment,
      'timestamp': FieldValue.serverTimestamp(),
    });
    await batch.commit();

    final created = await docRef.get();
    return MembershipRequest.fromJson(
      created.data() ?? payload,
      docId: docRef.id,
    );
  }

  /// Submits a UTR on an existing `pending_payment` request and records an audit log.
  Future<void> submitUtr({
    required String requestId,
    required String organizationId,
    required String ownerId,
    required String utrNumber,
  }) async {
    final docRef = _requestsRef.doc(requestId);
    final batch = _firestore.batch();
    batch.update(docRef, {
      'utrNumber': utrNumber.trim(),
      'status': MembershipRequestStatus.submitted,
      'submittedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.set(docRef.collection('auditLogs').doc(), {
      'event': 'utr_submitted',
      'organizationId': organizationId,
      'actorUid': ownerId,
      'utrNumber': utrNumber.trim(),
      'status': MembershipRequestStatus.submitted,
      'timestamp': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  static DateTime? _parseDate(dynamic v) {
    if (v is Timestamp) return v.toDate();
    if (v is DateTime) return v;
    if (v is String) return DateTime.tryParse(v);
    return null;
  }
}
