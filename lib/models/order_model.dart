import 'package:cloud_firestore/cloud_firestore.dart';

enum OrderStatus { pending, accepted, preparing, outForDelivery, delivered, cancelled }

extension OrderStatusX on OrderStatus {
  String get value => toString().split('.').last;

  static OrderStatus fromString(String value) {
    return OrderStatus.values.firstWhere(
      (e) => e.value.toLowerCase() == value.toLowerCase(),
      orElse: () => OrderStatus.pending,
    );
  }
}

/// Matches `orders/{orderId}` in the DDD.
/// NOTE: Per the SAD/DDD, this collection must only ever be written to
/// via Cloud Functions for status transitions tied to payment or fulfillment.
/// The client may only *create* a pending order request.
class OrderModel {
  final String orderId;
  final String customerId;
  final String providerId;
  final String mealPlanId;
  final String paymentId;
  final OrderStatus status;
  final double amount;
  final String deliveryAddress;
  final DateTime? orderDate;
  final DateTime? deliveryDate;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const OrderModel({
    required this.orderId,
    required this.customerId,
    required this.providerId,
    required this.mealPlanId,
    this.paymentId = '',
    this.status = OrderStatus.pending,
    required this.amount,
    this.deliveryAddress = '',
    this.orderDate,
    this.deliveryDate,
    this.createdAt,
    this.updatedAt,
  });

  factory OrderModel.fromMap(Map<String, dynamic> map, String id) {
    return OrderModel(
      orderId: id,
      customerId: map['customerId'] ?? '',
      providerId: map['providerId'] ?? '',
      mealPlanId: map['mealPlanId'] ?? '',
      paymentId: map['paymentId'] ?? '',
      status: OrderStatusX.fromString(map['status'] ?? 'pending'),
      amount: (map['amount'] ?? 0).toDouble(),
      deliveryAddress: map['deliveryAddress'] ?? '',
      orderDate: (map['orderDate'] as Timestamp?)?.toDate(),
      deliveryDate: (map['deliveryDate'] as Timestamp?)?.toDate(),
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'customerId': customerId,
      'providerId': providerId,
      'mealPlanId': mealPlanId,
      'paymentId': paymentId,
      'status': status.value,
      'amount': amount,
      'deliveryAddress': deliveryAddress,
      'orderDate': orderDate != null ? Timestamp.fromDate(orderDate!) : FieldValue.serverTimestamp(),
      'deliveryDate': deliveryDate != null ? Timestamp.fromDate(deliveryDate!) : null,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
