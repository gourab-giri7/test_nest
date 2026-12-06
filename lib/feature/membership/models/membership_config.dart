import 'package:cloud_firestore/cloud_firestore.dart';

/// Dynamic UPI payment configuration stored at `membershipConfig/current`.
/// Managed via Firebase Console (or future Admin Panel) without requiring app updates.
class MembershipConfig {
  final String qrImageUrl;
  final String upiId;
  final String payeeName;
  final String paymentInstructions;
  final bool isPaymentEnabled;
  final DateTime? updatedAt;

  const MembershipConfig({
    required this.qrImageUrl,
    required this.upiId,
    required this.payeeName,
    required this.paymentInstructions,
    required this.isPaymentEnabled,
    this.updatedAt,
  });

  /// Validates that [qrImageUrl] is a safe, well-formed HTTPS URL.
  bool get hasValidQrUrl {
    final uri = Uri.tryParse(qrImageUrl.trim());
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
  }

  bool get isReadyForPayment =>
      isPaymentEnabled &&
      upiId.trim().isNotEmpty &&
      payeeName.trim().isNotEmpty &&
      hasValidQrUrl;

  factory MembershipConfig.fromJson(Map<String, dynamic> json) {
    return MembershipConfig(
      qrImageUrl: (json['qrImageUrl'] ?? '').toString().trim(),
      upiId: (json['upiId'] ?? '').toString().trim(),
      payeeName: (json['payeeName'] ?? '').toString().trim(),
      paymentInstructions:
          (json['paymentInstructions'] ?? '').toString().trim(),
      isPaymentEnabled: json['isPaymentEnabled'] is bool
          ? json['isPaymentEnabled'] as bool
          : false,
      updatedAt: _parseDate(json['updatedAt']),
    );
  }

  Map<String, dynamic> toJson() => {
        'qrImageUrl': qrImageUrl,
        'upiId': upiId,
        'payeeName': payeeName,
        'paymentInstructions': paymentInstructions,
        'isPaymentEnabled': isPaymentEnabled,
        if (updatedAt != null) 'updatedAt': Timestamp.fromDate(updatedAt!),
      };

  static DateTime? _parseDate(dynamic v) {
    if (v is Timestamp) return v.toDate();
    if (v is DateTime) return v;
    if (v is String) return DateTime.tryParse(v);
    return null;
  }
}
