import 'package:cloud_firestore/cloud_firestore.dart';

/// Configurable membership tier stored in Firestore at `membershipPlans/{planId}`.
class MembershipPlan {
  final String planId;
  final String name;
  final String description;
  final double price;
  final String billingDuration;
  final int studentLimit;
  final int monthlyExamLimit;
  final List<String> features;
  final bool isActive;
  final int displayOrder;
  final DateTime? updatedAt;

  const MembershipPlan({
    required this.planId,
    required this.name,
    required this.description,
    required this.price,
    required this.billingDuration,
    required this.studentLimit,
    required this.monthlyExamLimit,
    required this.features,
    required this.isActive,
    required this.displayOrder,
    this.updatedAt,
  });

  bool get isFree => price <= 0;

  factory MembershipPlan.fromJson(
    Map<String, dynamic> json, {
    required String docId,
  }) {
    final rawFeatures = json['features'];
    final parsedFeatures = rawFeatures is List
        ? rawFeatures
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : <String>[];

    return MembershipPlan(
      planId: (json['planId'] ?? docId).toString().trim(),
      name: (json['name'] ?? '').toString().trim(),
      description: (json['description'] ?? '').toString().trim(),
      price: _parseDouble(json['price']),
      billingDuration:
          (json['billingDuration'] ?? 'monthly').toString().trim(),
      studentLimit: _parseInt(json['studentLimit']),
      monthlyExamLimit: _parseInt(json['monthlyExamLimit']),
      features: parsedFeatures,
      isActive: json['isActive'] is bool ? json['isActive'] as bool : true,
      displayOrder: _parseInt(json['displayOrder']),
      updatedAt: _parseDate(json['updatedAt']),
    );
  }

  Map<String, dynamic> toJson() => {
        'planId': planId,
        'name': name,
        'description': description,
        'price': price,
        'billingDuration': billingDuration,
        'studentLimit': studentLimit,
        'monthlyExamLimit': monthlyExamLimit,
        'features': features,
        'isActive': isActive,
        'displayOrder': displayOrder,
        if (updatedAt != null) 'updatedAt': Timestamp.fromDate(updatedAt!),
      };

  static double _parseDouble(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse((v ?? '').toString().trim()) ?? 0.0;
  }

  static int _parseInt(dynamic v) {
    if (v is num) return v.toInt();
    return int.tryParse((v ?? '').toString().trim()) ?? 0;
  }

  static DateTime? _parseDate(dynamic v) {
    if (v is Timestamp) return v.toDate();
    if (v is DateTime) return v;
    if (v is String) return DateTime.tryParse(v);
    return null;
  }
}
