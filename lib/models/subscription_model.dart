import 'package:cloud_firestore/cloud_firestore.dart';

/// Matches `subscriptions/{subscriptionId}` in the DDD.
class SubscriptionModel {
  final String subscriptionId;
  final String customerId;
  final String providerId;
  final String mealPlanId;
  final DateTime? startDate;
  final DateTime? endDate;
  final int remainingMeals;
  final String status; // active | paused | expired | cancelled
  final bool autoRenew;

  const SubscriptionModel({
    required this.subscriptionId,
    required this.customerId,
    required this.providerId,
    required this.mealPlanId,
    this.startDate,
    this.endDate,
    this.remainingMeals = 0,
    this.status = 'active',
    this.autoRenew = false,
  });

  factory SubscriptionModel.fromMap(Map<String, dynamic> map, String id) {
    return SubscriptionModel(
      subscriptionId: id,
      customerId: map['customerId'] ?? '',
      providerId: map['providerId'] ?? '',
      mealPlanId: map['mealPlanId'] ?? '',
      startDate: (map['startDate'] as Timestamp?)?.toDate(),
      endDate: (map['endDate'] as Timestamp?)?.toDate(),
      remainingMeals: map['remainingMeals'] ?? 0,
      status: map['status'] ?? 'active',
      autoRenew: map['autoRenew'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'customerId': customerId,
      'providerId': providerId,
      'mealPlanId': mealPlanId,
      'startDate': startDate != null ? Timestamp.fromDate(startDate!) : FieldValue.serverTimestamp(),
      'endDate': endDate != null ? Timestamp.fromDate(endDate!) : null,
      'remainingMeals': remainingMeals,
      'status': status,
      'autoRenew': autoRenew,
    };
  }
}
