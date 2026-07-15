import 'package:cloud_firestore/cloud_firestore.dart';

/// Matches `payments/{paymentId}` in the DDD.
/// SECURITY: Per the SAD, this collection is READ-ONLY from the client.
/// Only Cloud Functions may create/update payment records, after verifying
/// the Razorpay signature server-side. Never trust a client-reported
/// "payment success" callback to activate a subscription.
class PaymentModel {
  final String paymentId;
  final String orderId;
  final String customerId;
  final String providerId;
  final String gateway; // razorpay
  final String gatewayPaymentId;
  final double amount;
  final String currency;
  final String status; // created | success | failed | refunded
  final DateTime? createdAt;

  const PaymentModel({
    required this.paymentId,
    required this.orderId,
    required this.customerId,
    required this.providerId,
    this.gateway = 'razorpay',
    this.gatewayPaymentId = '',
    required this.amount,
    this.currency = 'INR',
    this.status = 'created',
    this.createdAt,
  });

  factory PaymentModel.fromMap(Map<String, dynamic> map, String id) {
    return PaymentModel(
      paymentId: id,
      orderId: map['orderId'] ?? '',
      customerId: map['customerId'] ?? '',
      providerId: map['providerId'] ?? '',
      gateway: map['gateway'] ?? 'razorpay',
      gatewayPaymentId: map['gatewayPaymentId'] ?? '',
      amount: (map['amount'] ?? 0).toDouble(),
      currency: map['currency'] ?? 'INR',
      status: map['status'] ?? 'created',
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
