import 'package:cloud_firestore/cloud_firestore.dart';

/// Matches `providers/{providerId}` in the DDD.
class ProviderModel {
  final String providerId;
  final String ownerName;
  final String businessName;
  final String phone;
  final String email;
  final String cityId;
  final String address;
  final double latitude;
  final double longitude;
  final double deliveryRadius;
  final bool isVerified;
  final double rating;
  final int totalReviews;
  final String status; // pending | verified | rejected | suspended
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ProviderModel({
    required this.providerId,
    required this.ownerName,
    required this.businessName,
    required this.phone,
    required this.email,
    this.cityId = '',
    this.address = '',
    this.latitude = 0.0,
    this.longitude = 0.0,
    this.deliveryRadius = 5.0,
    this.isVerified = false,
    this.rating = 0.0,
    this.totalReviews = 0,
    this.status = 'pending',
    this.createdAt,
    this.updatedAt,
  });

  factory ProviderModel.fromMap(Map<String, dynamic> map, String id) {
    return ProviderModel(
      providerId: id,
      ownerName: map['ownerName'] ?? '',
      businessName: map['businessName'] ?? '',
      phone: map['phone'] ?? '',
      email: map['email'] ?? '',
      cityId: map['cityId'] ?? '',
      address: map['address'] ?? '',
      latitude: (map['latitude'] ?? 0).toDouble(),
      longitude: (map['longitude'] ?? 0).toDouble(),
      deliveryRadius: (map['deliveryRadius'] ?? 5).toDouble(),
      isVerified: map['isVerified'] ?? false,
      rating: (map['rating'] ?? 0).toDouble(),
      totalReviews: map['totalReviews'] ?? 0,
      status: map['status'] ?? 'pending',
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'ownerName': ownerName,
      'businessName': businessName,
      'phone': phone,
      'email': email,
      'cityId': cityId,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'deliveryRadius': deliveryRadius,
      'isVerified': isVerified,
      'rating': rating,
      'totalReviews': totalReviews,
      'status': status,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
