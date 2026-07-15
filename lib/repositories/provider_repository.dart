import 'package:cloud_firestore/cloud_firestore.dart';
import '../config/firestore_paths.dart';
import '../core/result.dart';
import '../models/provider_model.dart';

/// UI never talks to Firestore directly - all reads for `providers` go
/// through here (SDD AI Development Rules).
class ProviderRepository {
  final FirebaseFirestore _firestore;

  ProviderRepository({FirebaseFirestore? firestore}) : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _collection => _firestore.collection(FirestorePaths.providers);

  /// Browse verified, active providers. Optionally filter by city.
  Stream<List<ProviderModel>> watchProviders({String? cityId}) {
    Query<Map<String, dynamic>> query = _collection.where('status', isEqualTo: 'verified');

    if (cityId != null && cityId.isNotEmpty) {
      query = query.where('cityId', isEqualTo: cityId);
    }

    return query.snapshots().map(
          (snapshot) => snapshot.docs.map((doc) => ProviderModel.fromMap(doc.data(), doc.id)).toList(),
        );
  }

  Future<Result<ProviderModel?>> getProvider(String providerId) async {
    try {
      final doc = await _collection.doc(providerId).get();
      if (!doc.exists) return const Result.success(null);
      return Result.success(ProviderModel.fromMap(doc.data()!, doc.id));
    } catch (e) {
      return Result.failure(AppFailure.network());
    }
  }
}
