import 'package:cloud_firestore/cloud_firestore.dart';
import '../config/firestore_paths.dart';
import '../core/result.dart';
import '../models/user_model.dart';

/// UI never talks to Firestore directly (SDD section 17 / AI Development Rules).
/// All reads/writes to the `users` collection go through this repository.
class UserRepository {
  final FirebaseFirestore _firestore;

  UserRepository({FirebaseFirestore? firestore}) : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _collection => _firestore.collection(FirestorePaths.users);

  Future<Result<UserModel?>> getUser(String uid) async {
    try {
      final doc = await _collection.doc(uid).get();
      if (!doc.exists) return const Result.success(null);
      return Result.success(UserModel.fromMap(doc.data()!, doc.id));
    } catch (e) {
      return Result.failure(AppFailure.network());
    }
  }

  Stream<UserModel?> watchUser(String uid) {
    return _collection.doc(uid).snapshots().map((doc) {
      if (!doc.exists) return null;
      return UserModel.fromMap(doc.data()!, doc.id);
    });
  }

  /// Creates the user profile the first time someone logs in via OTP.
  Future<Result<void>> createUserIfNotExists({
    required String uid,
    required String phone,
    String name = '',
  }) async {
    try {
      final docRef = _collection.doc(uid);
      final doc = await docRef.get();
      if (doc.exists) return const Result.success(null);

      final user = UserModel(
        uid: uid,
        name: name,
        email: '',
        phone: phone,
        isVerified: true, // phone was just verified via OTP
        status: 'active',
      );
      await docRef.set(user.toMap());
      return const Result.success(null);
    } catch (e) {
      return Result.failure(AppFailure.server());
    }
  }

  /// Customers may only update their own profile fields (enforced again by
  /// Firestore Security Rules server-side - this is defense in depth, not the
  /// actual security boundary).
  Future<Result<void>> updateProfile({
    required String uid,
    required Map<String, dynamic> fields,
  }) async {
    try {
      await _collection.doc(uid).update({
        ...fields,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return const Result.success(null);
    } catch (e) {
      return Result.failure(AppFailure.server());
    }
  }
}
