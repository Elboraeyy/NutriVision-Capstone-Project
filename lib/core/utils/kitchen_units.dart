// The recipe catalog's unit words (owner request, 2026-12-03): the catalog
// writes "1 small spoon (5 ml)", "2 large spoon (30 g)", "1/2 cup",
// "1 clove", "100 g". Recipes and pickers use the same words instead of
// abbreviations such as "tsp" and "tbsp".

final _largeSpoon = RegExp(
  r'\b(tbsps?|tablespoons?)\b\.?',
  caseSensitive: false,
);
final _smallSpoon = RegExp(r'\b(tsps?|teaspoons?)\b\.?', caseSensitive: false);

/// [text] with "tbsp"/"tablespoon" as "large spoon" and "tsp"/"teaspoon" as
/// "small spoon"; everything else is unchanged.
String catalogUnits(String text) => text
    .replaceAll(_largeSpoon, 'large spoon')
    .replaceAll(_smallSpoon, 'small spoon');

/// The name shown for a food unit. Logged foods keep "tbsp" and "tsp" as
/// their stored unit (their gram conversions depend on it); only the label
/// changes.
String unitLabel(String unit) => switch (unit.toLowerCase()) {
  'tbsp' => 'large spoon',
  'tsp' => 'small spoon',
  _ => unit,
};
