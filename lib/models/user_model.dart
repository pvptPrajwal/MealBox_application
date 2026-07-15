import 'package:cloud_firestore/cloud_firestore.dart';

/// Matches the `users/{uid}` document shape defined in the DDD.
class UserModel {
  final String uid;
  final String name;
  final String email;
  final String phone;
  final String photoUrl;
  final String role; // customer | provider | support | admin | superAdmin
  final String cityId;
  final String address;
  final bool isVerified;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? lastLogin;
  final String status; // active | suspended | deleted

  const UserModel({
    required this.uid,
    required this.name,
    required this.email,
    required this.phone,
    this.photoUrl = '',
    this.role = 'customer',
    this.cityId = '',
    this.address = '',
    this.isVerified = false,
    this.createdAt,
    this.updatedAt,
    this.lastLogin,
    this.status = 'active',
  });

  factory UserModel.fromMap(Map<String, dynamic> map, String uid) {
    return UserModel(
      uid: uid,
      name: map['name'] ?? '',
      email: map['email'] ?? '',
      phone: map['phone'] ?? '',
      photoUrl: map['photoUrl'] ?? '',
      role: map['role'] ?? 'customer',
      cityId: map['cityId'] ?? '',
      address: map['address'] ?? '',
      isVerified: map['isVerified'] ?? false,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
      lastLogin: (map['lastLogin'] as Timestamp?)?.toDate(),
      status: map['status'] ?? 'active',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'email': email,
      'phone': phone,
      'photoUrl': photoUrl,
      'role': role,
      'cityId': cityId,
      'address': address,
      'isVerified': isVerified,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'lastLogin': lastLogin != null ? Timestamp.fromDate(lastLogin!) : FieldValue.serverTimestamp(),
      'status': status,
    };
  }

  UserModel copyWith({
    String? name,
    String? email,
    String? photoUrl,
    String? cityId,
    String? address,
    bool? isVerified,
    String? status,
  }) {
    return UserModel(
      uid: uid,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone,
      photoUrl: photoUrl ?? this.photoUrl,
      role: role,
      cityId: cityId ?? this.cityId,
      address: address ?? this.address,
      isVerified: isVerified ?? this.isVerified,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
      lastLogin: lastLogin,
      status: status ?? this.status,
    );
  }
}
