/// A saved recipe in Firestore: `users/{uid}/savedRecipes/{recipeId}`.
///
/// Only the reference is stored (the Supabase meal id and when it was
/// saved); recipe content always comes from the Supabase catalog.
abstract final class SavedRecipeDocument {
  /// The subcollection under `users/{uid}`.
  static const collection = 'savedRecipes';

  static const recipeIdField = 'recipeId';
  static const savedAtField = 'savedAt';

  /// Every field the app writes. `firestore.rules` allows exactly these.
  static const fields = {recipeIdField, savedAtField};

  // Same pattern as isDocId() in firestore.rules.
  static final _idPattern = RegExp(r'^[A-Za-z0-9._~-]{1,128}$');

  /// Whether [recipeId] can be used as the document id.
  static bool isValidId(String recipeId) => _idPattern.hasMatch(recipeId);

  /// The document written when a recipe is saved. [serverTimestamp] is the
  /// data source's server timestamp sentinel; the rules require server time.
  static Map<String, Object> createPayload(
    String recipeId, {
    required Object serverTimestamp,
  }) => {recipeIdField: recipeId, savedAtField: serverTimestamp};

  /// Recipe ids ordered oldest saved first.
  ///
  /// A save not yet confirmed by the server has no `savedAt` and counts as
  /// the newest. Documents with an invalid id are skipped.
  static List<String> orderedIds(
    Iterable<({String id, DateTime? savedAt})> documents,
  ) {
    final valid = documents.where((d) => isValidId(d.id)).toList();
    valid.sort((a, b) {
      final aTime = a.savedAt;
      final bTime = b.savedAt;
      if (aTime == null && bTime == null) return a.id.compareTo(b.id);
      if (aTime == null) return 1;
      if (bTime == null) return -1;
      final byTime = aTime.compareTo(bTime);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });
    return [for (final d in valid) d.id];
  }
}
