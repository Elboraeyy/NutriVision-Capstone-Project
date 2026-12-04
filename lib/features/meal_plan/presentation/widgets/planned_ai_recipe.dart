import '../../../recommendations/domain/entities/recipe.dart';
import '../../../recommendations/domain/entities/recipe_ingredient.dart';
import '../../../recommendations/domain/entities/recipe_step.dart';
import '../../domain/entities/planned_meal.dart';

/// The recipe the AI wrote for [meal], for the shared recipe screen (shown
/// as a preview: no catalog lookup, no saving). Null for catalog meals.
Recipe? plannedAiRecipe(PlannedMeal meal) {
  final details = meal.aiRecipe;
  if (details == null) return null;
  return Recipe(
    id: meal.recipeId ?? 'ai-generated:plan:${meal.id}',
    title: meal.title,
    description: details.description,
    totalTime: '',
    difficulty: '',
    proteinPerServing: '${meal.proteinGrams} g protein',
    calories: meal.calories,
    protein: '${meal.proteinGrams} g',
    carbs: '${meal.carbsGrams} g',
    fat: '${meal.fatGrams} g',
    imageUrl: meal.imageUrl,
    ingredients: [
      for (final i in details.ingredients)
        RecipeIngredient(name: i.name, amount: i.amount),
    ],
    steps: [
      for (var n = 0; n < details.steps.length; n++)
        RecipeStep(
          number: '${n + 1}',
          title: '',
          description: details.steps[n],
        ),
    ],
    prepTime: '',
    cookTime: '',
    tagline: 'AI-generated recipe · values are estimates',
    categories: const [],
    allergens: details.allergens,
    mealTypes: {meal.type},
    servings: details.servings,
    isNutritionEstimate: true,
  );
}
