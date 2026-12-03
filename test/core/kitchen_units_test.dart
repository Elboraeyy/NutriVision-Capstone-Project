import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision_capstone_project/core/utils/kitchen_units.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/entities/ai_generated_recipe.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/presentation/widgets/ai_generated_recipe_mapper.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';

// Owner request, 2026-12-03: units use the recipe catalog's words ("small
// spoon", "large spoon"), not "tsp" / "tbsp". Plan:
// agents/tests/features/recipe_details.md.
void main() {
  test('abbreviations become the catalog words', () {
    expect(catalogUnits('2 tbsp'), '2 large spoon');
    expect(catalogUnits('¼ tsp each'), '¼ small spoon each');
    expect(catalogUnits('1 Tablespoon'), '1 large spoon');
    expect(catalogUnits('2 teaspoons ground'), '2 small spoon ground');
    expect(catalogUnits('Add 1 tsp salt.'), 'Add 1 small spoon salt.');
    expect(catalogUnits('150 g'), '150 g');
    // Words that only contain the letters are left alone.
    expect(catalogUnits('Tsparkle tbspoon'), 'Tsparkle tbspoon');
  });

  test('unit names in pickers use the catalog words', () {
    expect(unitLabel('tbsp'), 'large spoon');
    expect(unitLabel('tsp'), 'small spoon');
    expect(unitLabel('g'), 'g');
    expect(unitLabel('serving'), 'serving');
  });

  test('the sample recipes use the catalog words', () async {
    final recipes = await InMemoryRecommendationsRepository()
        .getRecommendedRecipes();
    final abbreviation = RegExp(r'\b(tbsp|tsp)\b', caseSensitive: false);
    for (final recipe in recipes) {
      for (final i in recipe.ingredients) {
        expect(abbreviation.hasMatch(i.amount), isFalse, reason: i.amount);
      }
      for (final step in recipe.steps) {
        expect(
          abbreviation.hasMatch(step.description),
          isFalse,
          reason: step.description,
        );
      }
    }
  });

  test('an AI recipe shows the catalog words', () {
    const generated = AiGeneratedRecipe(
      title: 'Tahini bowl',
      description: 'A bowl.',
      servings: 1,
      calories: 400,
      proteinGrams: 20,
      carbsGrams: 40,
      fatGrams: 15,
      mealTypes: ['lunch'],
      ingredients: [AiGeneratedIngredient(name: 'Tahini', quantity: '2 tbsp')],
      steps: ['Whisk 1 tsp lemon juice into the tahini.'],
    );

    final recipe = generated.toRecipe('ai-generated:1');
    expect(recipe.ingredients.single.amount, '2 large spoon');
    expect(
      recipe.steps.single.description,
      'Whisk 1 small spoon lemon juice into the tahini.',
    );
  });
}
