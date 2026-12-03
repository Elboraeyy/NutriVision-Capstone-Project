import '../../../recommendations/domain/entities/recipe.dart';
import '../../../recommendations/domain/entities/recipe_ingredient.dart';
import '../../../recommendations/domain/entities/recipe_step.dart';
import '../../domain/entities/ai_generated_recipe.dart';
import '../../../../core/utils/kitchen_units.dart';

/// Shows an [AiGeneratedRecipe] with the shared recipe screens and cards.
///
/// The resulting [Recipe] is never in the catalog: its id starts with
/// [idPrefix], so callers can tell it apart (no catalog lookup, no saving, no
/// recipe link on a diary entry).
extension AiGeneratedRecipeMapper on AiGeneratedRecipe {
  static const idPrefix = 'ai-generated:';

  static bool isGeneratedId(String id) => id.startsWith(idPrefix);

  Recipe toRecipe(String id) => Recipe(
    id: id,
    title: title,
    description: description,
    totalTime: '',
    difficulty: '',
    proteinPerServing: '$proteinGrams g protein',
    calories: calories,
    protein: '$proteinGrams g',
    carbs: '$carbsGrams g',
    fat: '$fatGrams g',
    imageUrl: '',
    ingredients: [
      for (final i in ingredients)
        // The catalog's unit words ("large spoon", not "tbsp").
        RecipeIngredient(name: i.name, amount: catalogUnits(i.quantity)),
    ],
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
    allergens: allergens,
    mealTypes: mealTypes.toSet(),
    servings: servings,
    isNutritionEstimate: true,
  );
}
