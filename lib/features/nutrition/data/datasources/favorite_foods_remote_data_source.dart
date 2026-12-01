import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/favorite_food_document.dart';

/// The signed-in account's favorite foods in Firestore
/// (`users/{uid}/favoriteFoods`).
abstract interface class FavoriteFoodsRemoteDataSource {
  /// The account's favorite food ids.
  ///
  /// Emits the cached set first (also offline), then again on every change:
  /// this device's writes immediately, other devices' writes when they sync.
  Stream<Set<String>> watchFavoriteFoodIds(String uid);

  /// Stars [foodId]. The local cache and [watchFavoriteFoodIds] update at
  /// once; the returned future completes when the server confirms, so
  /// callers must not wait for it (it never completes while offline).
  Future<void> add(String uid, String foodId);

  /// Unstars [foodId]; see [add] about the returned future.
  Future<void> remove(String uid, String foodId);
}

/// [FavoriteFoodsRemoteDataSource] backed by Cloud Firestore.
///
/// A write rejected by the server is rolled back in the cache by Firestore,
/// and [watchFavoriteFoodIds] emits the restored set.
class FirestoreFavoriteFoodsRemoteDataSource
    implements FavoriteFoodsRemoteDataSource {
  FirestoreFavoriteFoodsRemoteDataSource(this._firestore);

  final FirebaseFirestore _firestore;

  // `users` is the profile collection owned by the auth feature.
  CollectionReference<Map<String, dynamic>> _collection(String uid) =>
      _firestore
          .collection('users')
          .doc(uid)
          .collection(FavoriteFoodDocument.collection);

  @override
  Stream<Set<String>> watchFavoriteFoodIds(String uid) =>
      _collection(uid).snapshots().map(
        (snapshot) =>
            FavoriteFoodDocument.idsFrom(snapshot.docs.map((doc) => doc.id)),
      );

  @override
  Future<void> add(String uid, String foodId) {
    if (!FavoriteFoodDocument.isValidId(foodId)) {
      return Future.error(ArgumentError.value(foodId, 'foodId'));
    }
    return _collection(uid)
        .doc(foodId)
        .set(
          FavoriteFoodDocument.createPayload(
            foodId,
            serverTimestamp: FieldValue.serverTimestamp(),
          ),
        );
  }

  @override
  Future<void> remove(String uid, String foodId) {
    if (!FavoriteFoodDocument.isValidId(foodId)) {
      return Future.error(ArgumentError.value(foodId, 'foodId'));
    }
    return _collection(uid).doc(foodId).delete();
  }
}
