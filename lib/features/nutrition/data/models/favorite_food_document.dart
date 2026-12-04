/// A favorite food in Firestore: `users/{uid}/favoriteFoods/{foodId}`.
///
/// [foodId] is an id from the in-app food catalog. These are the foods
/// starred in Add Food; they are separate from the favorite-food
/// preferences chosen during onboarding.
abstract final class FavoriteFoodDocument {
  /// The subcollection under `users/{uid}`.
  static const collection = 'favoriteFoods';

  static const foodIdField = 'foodId';
  static const createdAtField = 'createdAt';

  /// Every field the app writes. `firestore.rules` allows exactly these.
  static const fields = {foodIdField, createdAtField};

  // Same pattern as isDocId() in firestore.rules.
  static final _idPattern = RegExp(r'^[A-Za-z0-9._~-]{1,128}$');

  /// Whether [foodId] can be used as the document id.
  static bool isValidId(String foodId) => _idPattern.hasMatch(foodId);

  /// The document written when a food is starred. [serverTimestamp] is the
  /// data source's server timestamp sentinel; the rules require server time.
  static Map<String, Object> createPayload(
    String foodId, {
    required Object serverTimestamp,
  }) => {foodIdField: foodId, createdAtField: serverTimestamp};

  /// The favorite ids from document ids, skipping invalid ones.
  static Set<String> idsFrom(Iterable<String> documentIds) =>
      documentIds.where(isValidId).toSet();
}
