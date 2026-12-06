import 'package:cloud_firestore/cloud_firestore.dart';

class MembershipRequestStatus {
  static const String pendingPayment = 'pending_payment';
  static const String submitted = 'submitted';
  static const String approved = 'approved';
  static const String rejected = 'rejected';

  static const Set<String> all = {
    pendingPayment,
    submitted,
    approved,
    rejected,
  };
}

/// Manual UPI payment request stored at `membershipRequests/{requestId}`.
class MembershipRequest {
  final String id;
  final String organizationId;
  final String ownerId;
  final String planId;
  final String planName;
  final double amount;
  final String paymentReference;
  final String? utrNumber;
  final String status;
  final DateTime? createdAt;
  final DateTime? submittedAt;
  final DateTime? reviewedAt;
  final String? rejectionReason;

  const MembershipRequest({
    required this.id,
    required this.organizationId,
    required this.ownerId,
    required this.planId,
    required this.planName,
    required this.amount,
    required this.paymentReference,
    this.utrNumber,
    required this.status,
    this.createdAt,
    this.submittedAt,
    this.reviewedAt,
    this.rejectionReason,
  });

  bool get isPendingPayment => status == MembershipRequestStatus.pendingPayment;
  bool get isSubmitted => status == MembershipRequestStatus.submitted;
  bool get isApproved => status == MembershipRequestStatus.approved;
  bool get isRejected => status == MembershipRequestStatus.rejected;

  factory MembershipRequest.fromJson(
    Map<String, dynamic> json, {
    required String docId,
  }) {
    final rawUtr = json['utrNumber']?.toString().trim();
    final rawRejection = json['rejectionReason']?.toString().trim();
    return MembershipRequest(
      id: docId,
      organizationId: (json['organizationId'] ?? '').toString().trim(),
      ownerId: (json['ownerId'] ?? '').toString().trim(),
      planId: (json['planId'] ?? '').toString().trim(),
      planName: (json['planName'] ?? '').toString().trim(),
      amount: _parseDouble(json['amount']),
      paymentReference: (json['paymentReference'] ?? '').toString().trim(),
      utrNumber: (rawUtr == null || rawUtr.isEmpty) ? null : rawUtr,
      status: (json['status'] ?? MembershipRequestStatus.pendingPayment)
          .toString()
          .trim(),
      createdAt: _parseDate(json['createdAt']),
      submittedAt: _parseDate(json['submittedAt']),
      reviewedAt: _parseDate(json['reviewedAt']),
      rejectionReason:
          (rawRejection == null || rawRejection.isEmpty) ? null : rawRejection,
    );
  }

  Map<String, dynamic> toJson() => {
        'organizationId': organizationId,
        'ownerId': ownerId,
        'planId': planId,
        'planName': planName,
        'amount': amount,
        'paymentReference': paymentReference,
        if (utrNumber != null) 'utrNumber': utrNumber,
        'status': status,
        if (createdAt != null) 'createdAt': Timestamp.fromDate(createdAt!),
        if (submittedAt != null)
          'submittedAt': Timestamp.fromDate(submittedAt!),
        if (reviewedAt != null) 'reviewedAt': Timestamp.fromDate(reviewedAt!),
        if (rejectionReason != null) 'rejectionReason': rejectionReason,
      };

  static double _parseDouble(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse((v ?? '').toString().trim()) ?? 0.0;
  }

  static DateTime? _parseDate(dynamic v) {
    if (v is Timestamp) return v.toDate();
    if (v is DateTime) return v;
    if (v is String) return DateTime.tryParse(v);
    return null;
  }
}
