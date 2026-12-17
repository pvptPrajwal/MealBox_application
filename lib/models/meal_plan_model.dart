import 'package:cloud_firestore/cloud_firestore.dart';

/// Matches `meal_plans/{mealPlanId}` in the DDD.
class MealPlanModel {
  final String mealPlanId;
  final String providerId;
  final int image;
  final String title;
  final String description;
  final String mealType; // veg | non_veg | jain | mixed
  final String duration; // daily | weekly | monthly
  final double price;
  final bool deliveryIncluded;
  final bool available;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const MealPlanModel({
    required this.mealPlanId,
    required this.providerId,
    required this.title,
    this.image = 0,
    this.description = '',
    this.mealType = 'veg',
    this.duration = 'monthly',
    this.price = 0.0,
    this.deliveryIncluded = true,
    this.available = true,
    this.createdAt,
    this.updatedAt,
  });

  factory MealPlanModel.fromMap(Map<String, dynamic> map, String id) {
    return MealPlanModel(
      mealPlanId: id,
      providerId: map['providerId'] ?? '',
      image: (map['image'] as int?) ?? 0,
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      mealType: map['mealType'] ?? 'veg',
      duration: map['duration'] ?? 'monthly',
      price: (map['price'] ?? 0).toDouble(),
      deliveryIncluded: map['deliveryIncluded'] ?? true,
      available: map['available'] ?? true,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'providerId': providerId,
      'image': image,
      'title': title,
      'description': description,
      'mealType': mealType,
      'duration': duration,
      'price': price,
      'deliveryIncluded': deliveryIncluded,
      'available': available,
      'createdAt':
          createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
