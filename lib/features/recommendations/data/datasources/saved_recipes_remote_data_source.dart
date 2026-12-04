import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/saved_recipe_document.dart';

/// The signed-in account's saved recipes in Firestore
/// (`users/{uid}/savedRecipes`). Recipe content stays in Supabase.
abstract interface class SavedRecipesRemoteDataSource {
  /// The account's saved recipe ids, oldest first.
  ///
  /// Emits the cached list first (also offline), then again on every change:
  /// this device's writes immediately, other devices' writes when they sync.
  Stream<List<String>> watchSavedRecipeIds(String uid);

  /// Saves [recipeId]. The local cache and [watchSavedRecipeIds] update at
  /// once; the returned future completes when the server confirms, so
  /// callers must not wait for it (it never completes while offline).
  Future<void> save(String uid, String recipeId);

  /// Removes [recipeId]; see [save] about the returned future.
  Future<void> remove(String uid, String recipeId);
}

/// [SavedRecipesRemoteDataSource] backed by Cloud Firestore.
///
/// A write rejected by the server is rolled back in the cache by Firestore,
/// and [watchSavedRecipeIds] emits the restored list.
class FirestoreSavedRecipesRemoteDataSource
    implements SavedRecipesRemoteDataSource {
  FirestoreSavedRecipesRemoteDataSource(this._firestore);

  final FirebaseFirestore _firestore;

  // `users` is the profile collection owned by the auth feature.
  CollectionReference<Map<String, dynamic>> _collection(String uid) =>
      _firestore
          .collection('users')
          .doc(uid)
          .collection(SavedRecipeDocument.collection);

  @override
  Stream<List<String>> watchSavedRecipeIds(String uid) =>
      _collection(uid).snapshots().map(
        (snapshot) => SavedRecipeDocument.orderedIds(
          snapshot.docs.map((doc) {
            final savedAt = doc.data()[SavedRecipeDocument.savedAtField];
            return (
              id: doc.id,
              savedAt: savedAt is Timestamp ? savedAt.toDate() : null,
            );
          }),
        ),
      );

  @override
  Future<void> save(String uid, String recipeId) {
    if (!SavedRecipeDocument.isValidId(recipeId)) {
      return Future.error(ArgumentError.value(recipeId, 'recipeId'));
    }
    return _collection(uid)
        .doc(recipeId)
        .set(
          SavedRecipeDocument.createPayload(
            recipeId,
            serverTimestamp: FieldValue.serverTimestamp(),
          ),
        );
  }

  @override
  Future<void> remove(String uid, String recipeId) {
    if (!SavedRecipeDocument.isValidId(recipeId)) {
      return Future.error(ArgumentError.value(recipeId, 'recipeId'));
    }
    return _collection(uid).doc(recipeId).delete();
  }
}
