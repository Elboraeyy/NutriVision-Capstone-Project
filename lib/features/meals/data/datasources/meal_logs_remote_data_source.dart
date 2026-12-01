import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/logged_meal.dart';
import '../models/meal_log_document.dart';

/// The signed-in account's logged meals in Firestore
/// (`users/{uid}/mealLogs`).
abstract interface class MealLogsRemoteDataSource {
  /// Meals logged at or after [since], in no particular order. Emits the
  /// cached list first (also offline), then again on every change: this
  /// device's writes immediately, other devices' writes when they sync.
  Stream<List<LoggedMeal>> watchMealsSince(String uid, DateTime since);

  /// Meals logged in `[startInclusive, endExclusive)` (for dates older than
  /// the watched window). Throws when neither the server nor the cache can
  /// answer.
  Future<List<LoggedMeal>> fetchMealsBetween(
    String uid,
    DateTime startInclusive,
    DateTime endExclusive,
  );

  /// One meal, or null when it does not exist. Throws when neither the
  /// server nor the cache can answer.
  Future<LoggedMeal?> fetchMeal(String uid, String mealId);

  /// Creates ([isNew]) or edits a meal. The cache updates at once; the
  /// returned future completes when the server confirms, so callers must not
  /// wait for it (it never completes while offline).
  Future<void> saveMeal(String uid, LoggedMeal meal, {required bool isNew});

  /// Deletes a meal; see [saveMeal] about the returned future.
  Future<void> deleteMeal(String uid, String mealId);
}

/// [MealLogsRemoteDataSource] backed by Cloud Firestore.
///
/// A write rejected by the server is rolled back in the cache by Firestore,
/// and [watchMealsSince] emits the restored list.
class FirestoreMealLogsRemoteDataSource implements MealLogsRemoteDataSource {
  FirestoreMealLogsRemoteDataSource(this._firestore);

  final FirebaseFirestore _firestore;

  // `users` is the profile collection owned by the auth feature.
  CollectionReference<Map<String, dynamic>> _collection(String uid) =>
      _firestore
          .collection('users')
          .doc(uid)
          .collection(MealLogDocument.collection);

  static List<LoggedMeal> _meals(QuerySnapshot<Map<String, dynamic>> s) => [
    for (final doc in s.docs)
      if (MealLogDocument.isValidId(doc.id)) _meal(doc.id, doc.data()),
  ];

  static LoggedMeal _meal(String id, Map<String, dynamic> data) {
    final loggedAt = data[MealLogDocument.loggedAtField];
    return MealLogDocument.fromFirestore(id, {
      ...data,
      MealLogDocument.loggedAtField: loggedAt is Timestamp
          ? loggedAt.toDate()
          : null,
    });
  }

  @override
  Stream<List<LoggedMeal>> watchMealsSince(String uid, DateTime since) =>
      _collection(uid)
          .where(
            MealLogDocument.loggedAtField,
            isGreaterThanOrEqualTo: Timestamp.fromDate(since),
          )
          .snapshots()
          .map(_meals);

  @override
  Future<List<LoggedMeal>> fetchMealsBetween(
    String uid,
    DateTime startInclusive,
    DateTime endExclusive,
  ) async {
    final query = _collection(uid)
        .where(
          MealLogDocument.loggedAtField,
          isGreaterThanOrEqualTo: Timestamp.fromDate(startInclusive),
        )
        .where(
          MealLogDocument.loggedAtField,
          isLessThan: Timestamp.fromDate(endExclusive),
        );
    return _meals(await query.get());
  }

  @override
  Future<LoggedMeal?> fetchMeal(String uid, String mealId) async {
    if (!MealLogDocument.isValidId(mealId)) return null;
    final snapshot = await _collection(uid).doc(mealId).get();
    final data = snapshot.data();
    return data == null ? null : _meal(snapshot.id, data);
  }

  @override
  Future<void> saveMeal(String uid, LoggedMeal meal, {required bool isNew}) {
    if (!MealLogDocument.isValidId(meal.id)) {
      return Future.error(ArgumentError.value(meal.id, 'meal.id'));
    }
    final data = MealLogDocument.toFirestore(
      meal,
      serverTimestamp: FieldValue.serverTimestamp(),
      isNew: isNew,
    );
    final doc = _collection(uid).doc(meal.id);
    // A new meal is a full set (with createdAt); an edit merges without
    // createdAt so the stored one is kept.
    return isNew ? doc.set(data) : doc.set(data, SetOptions(merge: true));
  }

  @override
  Future<void> deleteMeal(String uid, String mealId) {
    if (!MealLogDocument.isValidId(mealId)) {
      return Future.error(ArgumentError.value(mealId, 'mealId'));
    }
    return _collection(uid).doc(mealId).delete();
  }
}
