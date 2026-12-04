import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/utils/allergens.dart';
import '../../../../core/utils/kitchen_units.dart';
import '../../../recommendations/domain/entities/recipe.dart';
import '../../../recommendations/domain/entities/recipe_ingredient.dart';
import '../../../recommendations/domain/entities/recipe_step.dart';

/// A slot of a plan for the AI to write a recipe for.
class PlanRecipeSlot {
  const PlanRecipeSlot({
    required this.mealType,
    required this.calories,
    required this.proteinGrams,
  });

  final String mealType;
  final int calories;
  final int proteinGrams;

  Map<String, Object?> toJson() => {
    'mealType': mealType,
    'calories': calories,
    'proteinG': proteinGrams,
  };
}

/// What the AI needs to write plan recipes: only the slots, the diet, the
/// allergies, liked foods, and catalog titles to avoid (nothing else about
/// the user is sent).
class PlanRecipesRequest {
  const PlanRecipesRequest({
    required this.slots,
    this.dietaryPreferences = const [],
    this.allergies = const [],
    this.favoriteFoods = const [],
    this.avoidTitles = const [],
  });

  static const maxSlots = 8;

  final List<PlanRecipeSlot> slots;
  final List<String> dietaryPreferences;
  final List<String> allergies;
  final List<String> favoriteFoods;
  final List<String> avoidTitles;

  Map<String, Object?> toJson() => {
    'mode': 'plan',
    'slots': [for (final s in slots.take(maxSlots)) s.toJson()],
    'dietaryPreferences': dietaryPreferences.take(5).toList(),
    'allergies': allergies.take(12).toList(),
    'favoriteFoods': favoriteFoods.take(10).toList(),
    'avoidTitles': avoidTitles.take(60).toList(),
  };
}

/// Recipes the AI writes to mix into a generated meal plan, because the
/// catalog is small (owner request, 2026-12-04).
abstract interface class PlanRecipesRemoteDataSource {
  /// Complete recipes as [Recipe]s whose ids start with [idPrefix]; empty
  /// when the AI cannot answer (signed out, offline, timeout, bad reply).
  Future<List<Recipe>> recipesFor(PlanRecipesRequest request);
}

/// Ids of AI-written plan recipes; the same prefix as AI chat recipes, so
/// the recipe screens treat them alike (no catalog lookup, no saving).
const planRecipeIdPrefix = 'ai-generated:plan:';

bool isPlanAiRecipeId(String? id) =>
    id != null && id.startsWith('ai-generated:');

/// [PlanRecipesRemoteDataSource] backed by the Supabase Edge Function
/// `ai-chat` (mode "plan"). The model key never reaches the app.
class SupabasePlanRecipesRemoteDataSource
    implements PlanRecipesRemoteDataSource {
  SupabasePlanRecipesRemoteDataSource(
    this._functions,
    this._idToken, {
    this.timeout = const Duration(seconds: 45),
  });

  final FunctionsClient _functions;
  final Future<String?> Function() _idToken;
  final Duration timeout;

  @override
  Future<List<Recipe>> recipesFor(PlanRecipesRequest request) async {
    try {
      final token = await _idToken();
      if (token == null || token.isEmpty) return const [];
      final response = await _functions
          .invoke(
            'ai-chat',
            body: request.toJson(),
            headers: {'x-firebase-token': token},
          )
          .timeout(timeout);
      final data = response.data;
      if (data is! Map) return const [];
      return PlanRecipeParser.parseAll(data['recipes']);
    } on Object {
      // The plan is then made from the catalog alone.
      return const [];
    }
  }
}

/// Checks AI plan recipes on the device again (the proxy already did) and
/// turns them into [Recipe]s.
abstract final class PlanRecipeParser {
  static List<Recipe> parseAll(Object? value) {
    if (value is! List) return const [];
    final recipes = <Recipe>[];
    final seen = <String>{};
    for (final item in value.take(PlanRecipesRequest.maxSlots)) {
      final recipe = parse(item, index: recipes.length);
      if (recipe == null || !seen.add(recipe.title.toLowerCase())) continue;
      recipes.add(recipe);
    }
    return recipes;
  }

  static int? _number(Object? value, num min, num max) {
    if (value is! num || !value.isFinite || value < min || value > max) {
      return null;
    }
    return value.round();
  }

  static String? _text(Object? value, int max) {
    if (value is! String) return null;
    final text = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.isEmpty) return null;
    return text.length > max ? text.substring(0, max) : text;
  }

  /// Null when [json] is not a complete, plausible recipe.
  static Recipe? parse(Object? json, {int index = 0}) {
    if (json is! Map) return null;
    final title = _text(json['title'], 120);
    final calories = _number(json['calories'], 20, 3000);
    final protein = _number(json['proteinG'], 0, 300);
    final carbs = _number(json['carbsG'], 0, 500);
    final fat = _number(json['fatG'], 0, 300);
    final servings = _number(json['servings'], 1, 20) ?? 1;
    if (title == null ||
        calories == null ||
        protein == null ||
        carbs == null ||
        fat == null) {
      return null;
    }
    final fromMacros = protein * 4 + carbs * 4 + fat * 9;
    if ((calories - fromMacros).abs() >
        (fromMacros * .3 > 60 ? fromMacros * .3 : 60)) {
      return null;
    }
    final rawIngredients = json['ingredients'];
    final rawSteps = json['steps'];
    if (rawIngredients is! List || rawSteps is! List) return null;
    final ingredients = <RecipeIngredient>[
      for (final raw in rawIngredients.take(25))
        if (raw is Map &&
            _text(raw['name'], 80) != null &&
            _text(raw['quantity'], 40) != null)
          RecipeIngredient(
            name: _text(raw['name'], 80)!,
            amount: catalogUnits(_text(raw['quantity'], 40)!),
          ),
    ];
    final steps = [for (final raw in rawSteps.take(15)) ?_text(raw, 400)];
    if (ingredients.length < 2 || steps.length < 2) return null;
    final rawTypes = json['mealTypes'];
    final mealTypes = rawTypes is List
        ? {
            for (final t in rawTypes)
              if (t is String &&
                  const {'Breakfast', 'Lunch', 'Dinner', 'Snack'}.contains(t))
                t,
          }
        : <String>{};
    final key = title.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '-');
    return Recipe(
      id: '$planRecipeIdPrefix$index:$key',
      title: title,
      description: _text(json['description'], 200) ?? '',
      totalTime: '',
      difficulty: '',
      proteinPerServing: '$protein g protein',
      calories: calories,
      protein: '$protein g',
      carbs: '$carbs g',
      fat: '$fat g',
      imageUrl: '',
      ingredients: ingredients,
      steps: [
        for (var n = 0; n < steps.length; n++)
          RecipeStep(
            number: '${n + 1}',
            title: '',
            description: catalogUnits(steps[n]),
          ),
      ],
      prepTime: '',
      cookTime: '',
      tagline: 'AI-generated recipe · values are estimates',
      categories: const [],
      allergens: Allergens.detect([title, for (final i in ingredients) i.name]),
      mealTypes: mealTypes.isEmpty ? const {'Lunch', 'Dinner'} : mealTypes,
      servings: servings,
      isNutritionEstimate: true,
    );
  }
}
