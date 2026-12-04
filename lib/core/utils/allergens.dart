/// Allergen names and detection shared by every feature that filters food.
///
/// The app lets users pick allergens in two places with different labels
/// (onboarding offers "Milk" and "Wheat", Goals & Preferences offers "Dairy"
/// and "Gluten"), and the recipe catalog stores no allergen data at all. This
/// helper gives one canonical vocabulary, compares labels through it, and
/// derives a recipe's allergens from the ingredient names it lists.
///
/// Detection is deliberately conservative (it flags a food when in doubt) and
/// only as complete as the listed ingredients, so the UI must never claim a
/// recipe is "verified" free of an allergen.
abstract final class Allergens {
  /// The canonical allergen names.
  static const peanuts = 'Peanuts';
  static const treeNuts = 'Tree nuts';
  static const milk = 'Milk';
  static const eggs = 'Eggs';
  static const gluten = 'Gluten';
  static const soy = 'Soy';
  static const fish = 'Fish';
  static const shellfish = 'Shellfish';
  static const sesame = 'Sesame';

  static const all = [
    peanuts,
    treeNuts,
    milk,
    eggs,
    gluten,
    soy,
    fish,
    shellfish,
    sesame,
  ];

  static const _synonyms = <String, String>{
    'peanut': peanuts,
    'peanuts': peanuts,
    'groundnut': peanuts,
    'groundnuts': peanuts,
    'tree nut': treeNuts,
    'tree nuts': treeNuts,
    'nut': treeNuts,
    'nuts': treeNuts,
    'milk': milk,
    'dairy': milk,
    'lactose': milk,
    'egg': eggs,
    'eggs': eggs,
    'wheat': gluten,
    'gluten': gluten,
    'soy': soy,
    'soya': soy,
    'soybean': soy,
    'soybeans': soy,
    'fish': fish,
    'shellfish': shellfish,
    'seafood': shellfish,
    'sesame': sesame,
  };

  /// The canonical name for [label] ("Dairy" → "Milk", "Wheat" → "Gluten"),
  /// or [label] trimmed when it is not a known allergen.
  static String canonicalOf(String label) {
    final trimmed = label.trim();
    return _synonyms[trimmed.toLowerCase()] ?? trimmed;
  }

  /// Whether any of [dataAllergens] is one of [userAllergies], comparing
  /// canonical names without regard to case.
  static bool conflicts(
    Iterable<String> dataAllergens,
    Iterable<String> userAllergies,
  ) {
    final user = {for (final a in userAllergies) canonicalOf(a).toLowerCase()};
    if (user.isEmpty) return false;
    return dataAllergens.any(
      (a) => user.contains(canonicalOf(a).toLowerCase()),
    );
  }

  /// The user's allergens, from [dataAllergens], that conflict (canonical
  /// names), for messages such as "Contains: Milk".
  static Set<String> matching(
    Iterable<String> dataAllergens,
    Iterable<String> userAllergies,
  ) {
    final user = {for (final a in userAllergies) canonicalOf(a).toLowerCase()};
    return {
      for (final a in dataAllergens)
        if (user.contains(canonicalOf(a).toLowerCase())) canonicalOf(a),
    };
  }

  /// Whether [label] is one of the known allergens (through its synonyms).
  static bool isKnown(String label) => all.contains(canonicalOf(label));

  /// The allergies the user added themselves (not known allergens) that
  /// [texts] mention, such as "Mustard" in "dijon mustard" (owner request,
  /// 2026-12-03). The match ignores case and is deliberately broad (part of
  /// a word counts, and "Strawberries" also finds "strawberry"); it cannot
  /// know other names for the same food ("Dijon" alone is missed).
  static Set<String> mentioned(
    Iterable<String> texts,
    Iterable<String> userAllergies,
  ) {
    final text = texts.join(' ').toLowerCase();
    if (text.trim().isEmpty) return const {};
    final found = <String>{};
    for (final allergy in userAllergies) {
      final name = allergy.trim();
      if (name.isEmpty || isKnown(name)) continue;
      if (_forms(name.toLowerCase()).any(text.contains)) found.add(name);
    }
    return found;
  }

  /// [name] and its singular forms ("berries" → "berry", "nuts" → "nut").
  static Set<String> _forms(String name) => {
    name,
    if (name.length > 4 && name.endsWith('ies'))
      '${name.substring(0, name.length - 3)}y',
    if (name.length > 4 && name.endsWith('es'))
      name.substring(0, name.length - 2),
    if (name.length > 3 && name.endsWith('s'))
      name.substring(0, name.length - 1),
  };

  /// The user's allergies a food or recipe holds: known allergens from
  /// [dataAllergens] (canonical names) plus allergies the user added that
  /// its [texts] (name, ingredients) mention.
  static Set<String> matchingIn(
    Iterable<String> dataAllergens,
    Iterable<String> texts,
    Iterable<String> userAllergies,
  ) => {
    ...matching(dataAllergens, userAllergies),
    ...mentioned(texts, userAllergies),
  };

  // Phrases whose "milk"/"butter"/"cream" is not dairy. They are removed
  // before looking for milk; the plant they name (almond, soy, coconut) is
  // still detected on the original text.
  static final _notDairy = RegExp(
    r'\b(?:(?:coconut|almond|oat|soy|soya|rice|cashew|hazelnut|plant|nut|peanut|'
    r'sunflower|sesame|cocoa|shea|vegan)\s+(?:milk|butter|cream|yogh?urt|cheese)|'
    r'cream of tartar|butternut|buttercup)\b',
  );

  static final _patterns = <String, RegExp>{
    peanuts: RegExp(r'\b(?:peanuts?|groundnuts?)\b'),
    treeNuts: RegExp(
      r'\b(?:almonds?|walnuts?|pecans?|cashews?|pistachios?|hazelnuts?|'
      r'macadamias?|brazil nuts?|pine nuts?|chestnuts?|nuts?|marzipan|praline|'
      r'nutella|pesto)\b',
    ),
    eggs: RegExp(
      r'\b(?:eggs?|mayonnaise|mayo|aioli|meringue|albumen|egg noodles?)\b',
    ),
    gluten: RegExp(
      r'\b(?:wheat|flour|bread|breadcrumbs?|pasta|spaghetti|macaroni|penne|'
      r'lasagn[ae]|noodles?|couscous|bulgur|semolina|farro|barley|rye|seitan|'
      r'tortillas?|pita|naan|crackers?|orzo|pizza|bagels?|croissants?|toast|'
      r'soy sauce|tamari|panko|gnocchi|dumplings?|burger buns?|buns?)\b',
    ),
    soy: RegExp(
      r'\b(?:soy|soya|soybeans?|tofu|tempeh|edamame|miso|tamari|soy sauce)\b',
    ),
    fish: RegExp(
      r'\b(?:fish|salmon|tuna|cod|tilapia|trout|sardines?|anchov(?:y|ies)|'
      r'mackerel|haddock|halibut|sea bass|snapper|herring|swordfish|'
      r'fish sauce)\b',
    ),
    shellfish: RegExp(
      r'\b(?:shrimps?|prawns?|crabs?|lobsters?|clams?|mussels?|oysters?|'
      r'scallops?|crayfish|squid|calamari|octopus|shellfish)\b',
    ),
    sesame: RegExp(r'\b(?:sesame|tahini|hummus|halva|halvah)\b'),
  };

  static final _milk = RegExp(
    r'\b(?:milk|buttermilk|cheese|cheddar|mozzarella|parmesan|parmigiano|feta|'
    r'ricotta|halloumi|paneer|gouda|brie|gruyere|mascarpone|burrata|'
    r'cream cheese|butter|ghee|cream|yogh?urt|kefir|labneh|whey|casein|'
    r'custard|ice cream|ghee)\b',
  );

  // Flours and noodles that are not wheat.
  static final _notGluten = RegExp(
    r'\b(?:(?:almond|coconut|rice|chickpea|gram|corn|tapioca|potato|buckwheat|'
    r'cassava|oat)\s+(?:flour|noodles?|pasta)|corn tortillas?|gluten[- ]free)\b',
  );

  /// The allergens found in [texts] (a recipe's title and ingredient names),
  /// as canonical names.
  static Set<String> detect(Iterable<String> texts) {
    final found = <String>{};
    for (final raw in texts) {
      final text = raw.toLowerCase();
      if (text.trim().isEmpty) continue;
      for (final entry in _patterns.entries) {
        final scanned = entry.key == gluten
            ? text.replaceAll(_notGluten, ' ')
            : text;
        if (entry.value.hasMatch(scanned)) found.add(entry.key);
      }
      if (_milk.hasMatch(text.replaceAll(_notDairy, ' '))) found.add(milk);
    }
    return found;
  }
}
