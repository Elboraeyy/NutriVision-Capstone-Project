import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/daily_meal_plan.dart';
import '../models/meal_plan_document.dart';

/// The signed-in account's meal plans in Firestore
/// (`users/{uid}/mealPlans/{yyyy-MM-dd}`), one document per day.
abstract interface class MealPlansRemoteDataSource {
  /// The account's stored day plans keyed by `yyyy-MM-dd`. Emits the cached
  /// plans first (also offline), then again on every change: this device's
  /// writes immediately, other devices' writes when they sync.
  Stream<Map<String, DailyMealPlan>> watchPlans(String uid);

  /// Stores [plans] (one document per day, replacing each day). The cache
  /// updates at once; the returned future completes when the server
  /// confirms, so callers must not wait for it.
  Future<void> savePlans(String uid, List<DailyMealPlan> plans);
}

/// [MealPlansRemoteDataSource] backed by Cloud Firestore.
///
/// A write rejected by the server is rolled back in the cache by Firestore,
/// and [watchPlans] emits the restored plans.
class FirestoreMealPlansRemoteDataSource implements MealPlansRemoteDataSource {
  FirestoreMealPlansRemoteDataSource(this._firestore);

  final FirebaseFirestore _firestore;

  // `users` is the profile collection owned by the auth feature.
  CollectionReference<Map<String, dynamic>> _collection(String uid) =>
      _firestore
          .collection('users')
          .doc(uid)
          .collection(MealPlanDocument.collection);

  @override
  Stream<Map<String, DailyMealPlan>> watchPlans(String uid) =>
      _collection(uid).snapshots().map(
        (snapshot) => {
          for (final doc in snapshot.docs)
            if (MealPlanDocument.isValidId(doc.id))
              doc.id: MealPlanDocument.fromFirestore(doc.id, doc.data()),
        },
      );

  @override
  Future<void> savePlans(String uid, List<DailyMealPlan> plans) {
    if (plans.isEmpty) return Future.value();
    final batch = _firestore.batch();
    for (final plan in plans) {
      batch.set(
        _collection(uid).doc(MealPlanDocument.idFor(plan.date)),
        MealPlanDocument.toFirestore(
          plan,
          serverTimestamp: FieldValue.serverTimestamp(),
        ),
      );
    }
    return batch.commit();
  }
}
