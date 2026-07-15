import 'package:cloud_firestore/cloud_firestore.dart';
import '../config/firestore_paths.dart';
import '../models/meal_plan_model.dart';

class MealPlanRepository {
  final FirebaseFirestore _firestore;

  MealPlanRepository({FirebaseFirestore? firestore}) : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _collection => _firestore.collection(FirestorePaths.mealPlans);

  /// All available meal plans for a given provider.
  Stream<List<MealPlanModel>> watchMealPlansForProvider(String providerId) {
    return _collection
        .where('providerId', isEqualTo: providerId)
        .where('available', isEqualTo: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map((doc) => MealPlanModel.fromMap(doc.data(), doc.id)).toList(),
        );
  }
}
