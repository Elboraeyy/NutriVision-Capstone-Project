/// A short, personal tip derived from the user's own logs, targets, and water
/// intake, optionally pointing at one real recipe from the catalog.
class NutritionTip {
  const NutritionTip({
    required this.id,
    required this.category,
    required this.headline,
    required this.body,
    this.recipeId,
    this.recipeTitle,
    this.routeName,
    this.routeLabel,
    this.askAiPrompt,
  });

  /// Stable key, for example `protein-low`.
  final String id;

  /// A short label such as `Protein` or `Water`.
  final String category;
  final String headline;

  /// What the data says, with the user's real numbers.
  final String body;

  /// A catalog recipe that fits the tip (already safe for the user's
  /// allergies and diet).
  final String? recipeId;
  final String? recipeTitle;

  /// An app route the tip can open, with its button label.
  final String? routeName;
  final String? routeLabel;

  /// A question the user can send to the AI assistant about this tip.
  final String? askAiPrompt;
}
