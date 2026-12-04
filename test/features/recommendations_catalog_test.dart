import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/core/config/supabase_config.dart';
import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/features/home/data/repositories/in_memory_home_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/datasources/meal_catalog_remote_data_source.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/datasources/supabase_meal_catalog_remote_data_source.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/mappers/meal_recipe_mapper.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/models/ingredient_dto.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/models/meal_dto.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/models/preparation_step_dto.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/supabase_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/repositories/recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/get_recipe_details.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/get_recommended_recipes.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/get_saved_recipes.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/search_recipes.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/toggle_save_recipe.dart';
import 'package:nutrivision_capstone_project/features/recommendations/presentation/bloc/recommendations_bloc.dart';
import 'package:nutrivision_capstone_project/main.dart';

/// A PostgREST-shaped `meals` row with embedded relations.
Map<String, dynamic> mealRow({
  String id = 'meal-ful-medames',
  String name = 'Ful medames',
  Object? calories = 410.4,
  Object? protein = 22.6,
  Object? carbs = '48.2',
  Object? fat = 11,
  Object? servings = 2,
  String? category = 'Breakfast',
  String? cuisine = 'Egyptian',
  List<Map<String, dynamic>>? ingredients,
  List<Map<String, dynamic>>? steps,
  List<Map<String, dynamic>>? mealTags,
}) => {
  'id': id,
  'slug': 'ful-medames',
  'name': name,
  'cuisine': cuisine,
  'category': category,
  'description': 'Slow-cooked fava beans with lemon and cumin.',
  'servings': servings,
  'calories_kcal': calories,
  'protein_g': protein,
  'carbohydrates_g': carbs,
  'fat_g': fat,
  'image_path': 'meals/$id.jpg',
  'image_url':
      'https://example.supabase.co/storage/v1/object/public/meal-images/meals/$id.jpg',
  'is_estimate': true,
  'created_at': '2026-01-01T00:00:00+00:00',
  'ingredients':
      ingredients ??
      [
        {'id': 11, 'name': 'fava beans 250 g', 'quantity': 'as listed'},
        {'id': 12, 'name': 'lemon', 'quantity': '1 juiced'},
        {'id': 13, 'name': 'cumin 1 tsp', 'quantity': null},
      ],
  'preparation_steps':
      steps ??
      [
        {'id': 23, 'step_number': 3, 'instruction': 'Serve warm.'},
        {'id': 21, 'step_number': 1, 'instruction': 'Simmer the beans.'},
        {'id': 22, 'step_number': '2', 'instruction': 'Mash with lemon.'},
      ],
  'meal_tags':
      mealTags ??
      [
        {
          'tag_id': 1,
          'tags': {'id': 1, 'name': 'Vegan'},
        },
        {
          'tag_id': 2,
          'tags': {'id': 2, 'name': 'High Protein'},
        },
      ],
};

class FakeMealCatalogDataSource implements MealCatalogRemoteDataSource {
  FakeMealCatalogDataSource(this.rows);

  List<Map<String, dynamic>> rows;
  Object? error;
  int fetchCount = 0;

  @override
  Future<List<MealDto>> fetchMeals() async {
    fetchCount++;
    final failure = error;
    if (failure != null) throw failure;
    return SupabaseMealCatalogRemoteDataSource.parseRows(rows);
  }
}

List<Map<String, dynamic>> fiftyMeals() => [
  for (var i = 1; i <= 50; i++)
    mealRow(
      id: 'meal-${i.toString().padLeft(3, '0')}',
      name: 'Catalog meal $i',
      calories: 300 + i,
      protein: 10 + i / 2,
    ),
];

SupabaseRecommendationsRepository repositoryFor(
  FakeMealCatalogDataSource source, {
  LocalKeyValueStore? store,
}) => SupabaseRecommendationsRepository(
  remoteDataSource: source,
  store: store ?? InMemoryKeyValueStore(),
);

RecommendationsBloc blocFor(RecommendationsRepository repository) =>
    RecommendationsBloc(
      getRecommendedRecipes: GetRecommendedRecipes(repository),
      getRecipeDetails: GetRecipeDetails(repository),
      searchRecipes: SearchRecipes(repository),
      toggleSaveRecipe: ToggleSaveRecipe(repository),
      getSavedRecipes: GetSavedRecipes(repository),
      repository: repository,
    );

void main() {
  group('SupabaseConfig', () {
    test('accepts an https project URL and anon key', () {
      final config = const SupabaseConfig(
        url: ' https://abc.supabase.co ',
        anonKey: ' anon ',
      ).validated();
      expect(config.url, 'https://abc.supabase.co');
      expect(config.anonKey, 'anon');
    });

    test('names the missing keys without echoing values', () {
      expect(
        () => const SupabaseConfig(url: '', anonKey: '').validated(),
        throwsA(
          isA<SupabaseConfigException>().having(
            (e) => e.message,
            'message',
            allOf(contains('SUPABASE_URL'), contains('SUPABASE_ANON_KEY')),
          ),
        ),
      );
      expect(
        () => const SupabaseConfig(
          url: 'https://abc.supabase.co',
          anonKey: '',
        ).validated(),
        throwsA(isA<SupabaseConfigException>()),
      );
    });

    test('rejects plain http except for a local instance', () {
      expect(
        () => const SupabaseConfig(
          url: 'http://abc.supabase.co',
          anonKey: 'k',
        ).validated(),
        throwsA(isA<SupabaseConfigException>()),
      );
      expect(
        const SupabaseConfig(
          url: 'http://127.0.0.1:54321',
          anonKey: 'k',
        ).validated().url,
        'http://127.0.0.1:54321',
      );
    });

    test('is empty when no --dart-define is passed (tests)', () {
      final config = SupabaseConfig.fromEnvironment();
      expect(config.url, isEmpty);
      expect(() => config.validated(), throwsA(isA<SupabaseConfigException>()));
    });
  });

  group('MealDto parsing', () {
    test('parses every column and embedded relation', () {
      final dto = MealDto.fromJson(mealRow());
      expect(dto.id, 'meal-ful-medames');
      expect(dto.slug, 'ful-medames');
      expect(dto.name, 'Ful medames');
      expect(dto.cuisine, 'Egyptian');
      expect(dto.category, 'Breakfast');
      expect(dto.servings, 2);
      expect(dto.isEstimate, isTrue);
      expect(dto.imagePath, 'meals/meal-ful-medames.jpg');
      expect(dto.imageUrl, startsWith('https://'));
      expect(dto.ingredients, hasLength(3));
      expect(dto.preparationSteps, hasLength(3));
      expect(dto.mealTags.map((t) => t.tag?.name), ['Vegan', 'High Protein']);
    });

    test('converts numeric values from numbers and strings', () {
      final dto = MealDto.fromJson(
        mealRow(calories: '512.6', protein: 30, carbs: 41.0, fat: 'n/a'),
      );
      expect(dto.caloriesKcal, 512.6);
      expect(dto.proteinG, 30.0);
      expect(dto.carbohydratesG, 41.0);
      expect(dto.fatG, isNull);
      expect(MealDto.fromJson(mealRow(servings: '3')).servings, 3);
      expect(MealDto.fromJson(mealRow(servings: 2.0)).servings, 2);
      expect(MealDto.fromJson(mealRow(servings: 2.5)).servings, isNull);
    });

    test('treats absent, null, and blank optional fields as null', () {
      final dto = MealDto.fromJson({
        'id': 'meal-min',
        'name': 'Minimal',
        'description': '   ',
        'image_url': null,
      });
      expect(dto.description, isNull);
      expect(dto.imageUrl, isNull);
      expect(dto.cuisine, isNull);
      expect(dto.servings, isNull);
      expect(dto.caloriesKcal, isNull);
      expect(dto.isEstimate, isNull);
      expect(dto.ingredients, isEmpty);
      expect(dto.preparationSteps, isEmpty);
      expect(dto.mealTags, isEmpty);
    });

    test('requires id and name', () {
      expect(() => MealDto.fromJson({'name': 'No id'}), throwsFormatException);
      expect(() => MealDto.fromJson({'id': 'x'}), throwsFormatException);
    });

    test('parseRows skips malformed rows and keeps valid ones', () {
      final meals = SupabaseMealCatalogRemoteDataSource.parseRows([
        mealRow(id: 'a'),
        {'name': 'missing id'},
        'not a map',
        mealRow(id: 'b'),
      ]);
      expect(meals.map((m) => m.id), ['a', 'b']);
    });
  });

  group('MealRecipeMapper', () {
    test('maps meal fields and preserves the database id', () {
      final recipe = MealRecipeMapper.toRecipe(MealDto.fromJson(mealRow()));
      expect(recipe.id, 'meal-ful-medames');
      expect(recipe.title, 'Ful medames');
      expect(
        recipe.description,
        'Slow-cooked fava beans with lemon and cumin.',
      );
      expect(recipe.calories, 410);
      expect(recipe.protein, '23 g');
      expect(recipe.proteinGrams, 23);
      expect(recipe.carbs, '48 g');
      expect(recipe.fat, '11 g');
      expect(recipe.servings, 2);
      expect(recipe.isNutritionEstimate, isTrue);
    });

    test('uses image_url directly, never image_path', () {
      final row = mealRow();
      final recipe = MealRecipeMapper.toRecipe(MealDto.fromJson(row));
      expect(recipe.imageUrl, row['image_url']);
      final noUrl = MealRecipeMapper.toRecipe(
        MealDto.fromJson({...row, 'image_url': null}),
      );
      expect(noUrl.imageUrl, isEmpty);
    });

    test('keeps category, cuisine, and tags distinct', () {
      final recipe = MealRecipeMapper.toRecipe(MealDto.fromJson(mealRow()));
      expect(recipe.categories, ['Breakfast']);
      expect(recipe.cuisine, 'Egyptian');
      expect(recipe.tags, ['Vegan', 'High Protein']);
      expect(recipe.dietaryTags, {'vegan', 'high-protein'});
      expect(recipe.categories, isNot(contains('Egyptian')));
    });

    test('does not invent unavailable fields', () {
      final recipe = MealRecipeMapper.toRecipe(
        MealDto.fromJson(mealRow(category: 'Main course', mealTags: [])),
      );
      expect(recipe.totalTime, isEmpty);
      expect(recipe.prepTime, isEmpty);
      expect(recipe.cookTime, isEmpty);
      expect(recipe.difficulty, isEmpty);
      expect(recipe.allergens, isEmpty);
      // Defaults such as Lunch/Dinner or "High Protein" are not applied.
      expect(recipe.mealTypes, isEmpty);
      expect(recipe.categories, ['Main course']);
      expect(recipe.tags, isEmpty);
    });

    test('meal types come only from exact slot names', () {
      final recipe = MealRecipeMapper.toRecipe(
        MealDto.fromJson(
          mealRow(
            category: 'breakfast',
            mealTags: [
              {
                'tag_id': 5,
                'tags': {'id': 5, 'name': 'Snack'},
              },
              {
                'tag_id': 6,
                'tags': {'id': 6, 'name': 'Snack-friendly'},
              },
            ],
          ),
        ),
      );
      expect(recipe.mealTypes, {'Breakfast', 'Snack'});
    });

    test('handles null nutrition without fabricating values', () {
      final recipe = MealRecipeMapper.toRecipe(
        MealDto.fromJson(
          mealRow(calories: null, protein: null, carbs: null, fat: null),
        ),
      );
      expect(recipe.calories, 0);
      expect(recipe.protein, isEmpty);
      expect(recipe.proteinPerServing, isEmpty);
      expect(recipe.carbs, isEmpty);
      expect(recipe.fat, isEmpty);
    });

    test('splits the stored text into name and amount, never showing '
        '"as listed"', () {
      final ingredient = MealRecipeMapper.toIngredient(
        const IngredientDto(
          id: 1,
          mealId: 'm',
          name: 'fava beans 250 g',
          quantity: 'As Listed',
        ),
      );
      expect(ingredient.name, 'Fava beans');
      expect(ingredient.amount, '250 g');
      final recipe = MealRecipeMapper.toRecipe(MealDto.fromJson(mealRow()));
      // Only the first letter is capitalized for display.
      expect(recipe.ingredients.map((i) => i.name), [
        'Fava beans',
        'Lemon',
        'Cumin',
      ]);
      expect(recipe.ingredients.map((i) => i.amount), [
        '250 g',
        '1 juiced',
        '1 tsp',
      ]);
      // Nothing is added or lost: name + amount is the stored text.
      for (final i in recipe.ingredients.where((i) => i.name != 'Lemon')) {
        expect(
          mealRow()['ingredients'].map((r) => r['name']),
          contains('${i.name} ${i.amount}'.toLowerCase()),
        );
      }
    });

    test('orders preparation steps by step_number', () {
      final steps = MealRecipeMapper.toSteps(const [
        PreparationStepDto(
          id: 9,
          mealId: 'm',
          stepNumber: 2,
          instruction: 'Second',
        ),
        PreparationStepDto(
          id: 8,
          mealId: 'm',
          stepNumber: 10,
          instruction: 'Tenth',
        ),
        PreparationStepDto(
          id: 7,
          mealId: 'm',
          stepNumber: 1,
          instruction: 'First',
        ),
      ]);
      expect(steps.map((s) => s.number), ['1', '2', '10']);
      expect(steps.map((s) => s.description), ['First', 'Second', 'Tenth']);
      expect(steps.every((s) => s.title.isEmpty), isTrue);
    });

    test('deduplicates tags and skips unreadable tag relations', () {
      final recipe = MealRecipeMapper.toRecipe(
        MealDto.fromJson(
          mealRow(
            mealTags: [
              {
                'tag_id': 1,
                'tags': {'id': 1, 'name': 'Vegan'},
              },
              {
                'tag_id': 1,
                'tags': {'id': 1, 'name': 'vegan'},
              },
              {'tag_id': 3, 'tags': null},
            ],
          ),
        ),
      );
      expect(recipe.tags, ['Vegan']);
    });
  });

  group('SupabaseRecommendationsRepository', () {
    test('retrieves and maps all 50 catalog recipes', () async {
      final source = FakeMealCatalogDataSource(fiftyMeals());
      final repository = repositoryFor(source);
      final recipes = await repository.getRecommendedRecipes();

      expect(recipes, hasLength(50));
      expect(
        recipes.map((r) => r.id).toSet(),
        fiftyMeals().map((m) => m['id']).toSet(),
      );
      expect(recipes.where((r) => r.isFeatured), hasLength(1));
      expect(recipes.every((r) => r.imageUrl.startsWith('https://')), isTrue);
      repository.dispose();
    });

    test('never includes the in-memory sample recipes', () async {
      final repository = repositoryFor(FakeMealCatalogDataSource(fiftyMeals()));
      final recipes = await repository.getRecommendedRecipes();
      final sampleIds =
          (await InMemoryRecommendationsRepository().getRecommendedRecipes())
              .map((r) => r.id)
              .toSet();
      expect(sampleIds, isNotEmpty);
      expect(recipes.any((r) => sampleIds.contains(r.id)), isFalse);
      expect(await repository.getRecipeById(sampleIds.first), isNull);
      repository.dispose();
    });

    test('returns an empty list for an empty catalog', () async {
      final repository = repositoryFor(FakeMealCatalogDataSource([]));
      expect(await repository.getRecommendedRecipes(), isEmpty);
      expect(await repository.searchRecipes(query: 'salmon'), isEmpty);
      expect(await repository.getSavedRecipes(), isEmpty);
      repository.dispose();
    });

    test('fetches once and caches the catalog', () async {
      final source = FakeMealCatalogDataSource(fiftyMeals());
      final repository = repositoryFor(source);
      await Future.wait([
        repository.initialize(),
        repository.getRecommendedRecipes(),
        repository.getRecipeById('meal-001'),
      ]);
      await repository.searchRecipes(query: 'meal');
      expect(source.fetchCount, 1);
      repository.dispose();
    });

    test('deduplicates repeated rows by database id', () async {
      final repository = repositoryFor(
        FakeMealCatalogDataSource([mealRow(id: 'x'), mealRow(id: 'x')]),
      );
      expect(await repository.getRecommendedRecipes(), hasLength(1));
      repository.dispose();
    });

    test('surfaces remote errors and retries on the next call', () async {
      final source = FakeMealCatalogDataSource(fiftyMeals())
        ..error = const MealCatalogException('Catalog unavailable');
      final repository = repositoryFor(source);

      await expectLater(
        repository.getRecommendedRecipes(),
        throwsA(isA<MealCatalogException>()),
      );

      source.error = null;
      expect(await repository.getRecommendedRecipes(), hasLength(50));
      expect(source.fetchCount, 2);
      repository.dispose();
    });

    test('finds recipes by id, search query, and macro filters', () async {
      final repository = repositoryFor(FakeMealCatalogDataSource(fiftyMeals()));
      final recipe = await repository.getRecipeById('meal-010');
      expect(recipe?.title, 'Catalog meal 10');
      expect(recipe?.steps.map((s) => s.number), ['1', '2', '3']);

      final byName = await repository.searchRecipes(query: 'meal 10');
      expect(byName.map((r) => r.id), ['meal-010']);
      final byIngredient = await repository.searchRecipes(
        ingredients: ['fava'],
      );
      expect(byIngredient, hasLength(50));
      final lowCalorie = await repository.searchRecipes(maxCalories: 305);
      expect(lowCalorie, hasLength(5));
      repository.dispose();
    });

    test('persists saved recipes locally by catalog id', () async {
      final store = InMemoryKeyValueStore();
      final repository = repositoryFor(
        FakeMealCatalogDataSource(fiftyMeals()),
        store: store,
      );
      await repository.toggleSaveRecipe('meal-002');
      expect((await repository.getSavedRecipes()).map((r) => r.id), [
        'meal-002',
      ]);
      repository.dispose();

      final reopened = repositoryFor(
        FakeMealCatalogDataSource(fiftyMeals()),
        store: store,
      );
      final saved = await reopened.getSavedRecipes();
      expect(saved.single.id, 'meal-002');
      expect(saved.single.isSaved, isTrue);
      reopened.dispose();
    });
  });

  group('RecommendationsBloc with the Supabase repository', () {
    test('loads catalog recipes into the state', () async {
      final repository = repositoryFor(FakeMealCatalogDataSource(fiftyMeals()));
      final bloc = blocFor(repository);
      final done = bloc.stream.firstWhere(
        (s) => s.status == RecommendationsStatus.success,
      );
      bloc.add(const RecommendationsStarted());
      final state = await done;

      expect(state.recipes, hasLength(50));
      expect(state.featuredRecipe, isNotNull);
      expect(state.filteredRecipes, isNotEmpty);
      await bloc.close();
      repository.dispose();
    });

    test('emits failure with a user-safe message on remote errors', () async {
      final source = FakeMealCatalogDataSource(fiftyMeals())
        ..error = const MealCatalogException('Catalog unavailable');
      final repository = repositoryFor(source);
      final bloc = blocFor(repository);
      final failed = bloc.stream.firstWhere(
        (s) => s.status == RecommendationsStatus.failure,
      );
      bloc.add(const RecommendationsStarted());
      final state = await failed;

      expect(state.message, contains('Catalog unavailable'));
      expect(state.recipes, isEmpty);

      // "Try again" re-dispatches RecommendationsStarted.
      source.error = null;
      final recovered = bloc.stream.firstWhere(
        (s) => s.status == RecommendationsStatus.success,
      );
      bloc.add(const RecommendationsStarted());
      expect((await recovered).recipes, hasLength(50));
      await bloc.close();
      repository.dispose();
    });

    test('toggling a save updates saved recipes', () async {
      final repository = repositoryFor(FakeMealCatalogDataSource(fiftyMeals()));
      final bloc = blocFor(repository);
      bloc.add(const RecommendationsStarted());
      await bloc.stream.firstWhere(
        (s) => s.status == RecommendationsStatus.success,
      );
      final saved = bloc.stream.firstWhere((s) => s.savedRecipes.isNotEmpty);
      bloc.add(const RecipeSaveToggled('meal-005'));
      expect((await saved).savedRecipes.single.id, 'meal-005');
      await bloc.close();
      repository.dispose();
    });
  });

  group('Home suggestion with the remote catalog', () {
    test('suggests a catalog recipe', () async {
      final repository = repositoryFor(FakeMealCatalogDataSource(fiftyMeals()));
      final home = InMemoryHomeRepository(
        recommendationsRepository: repository,
      );
      final dashboard = await home.getDashboard();
      expect(dashboard.suggestion?.recipeId, startsWith('meal-'));
      expect(dashboard.suggestion?.imageUrl, startsWith('https://'));
      repository.dispose();
    });

    test('still loads the dashboard when the catalog is unavailable', () async {
      final source = FakeMealCatalogDataSource(fiftyMeals())
        ..error = const MealCatalogException('Catalog unavailable');
      final home = InMemoryHomeRepository(
        recommendationsRepository: repositoryFor(source),
      );
      final dashboard = await home.getDashboard();
      expect(dashboard.suggestion, isNull);
    });
  });

  group('Dependency selection', () {
    Future<RecommendationsRepository> pumpApp(
      WidgetTester tester,
      NutriVisionApp app,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(390, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(app);
      final context = tester.element(find.byType(MaterialApp));
      final repository = context.read<RecommendationsRepository>();
      // Let the splash timers finish before the test ends.
      await tester.pump(const Duration(milliseconds: 1200));
      await tester.pumpAndSettle();
      return repository;
    }

    testWidgets('uses the Supabase repository when a catalog is provided', (
      tester,
    ) async {
      final source = FakeMealCatalogDataSource(fiftyMeals());
      final repository = await pumpApp(
        tester,
        NutriVisionApp(mealCatalogDataSource: source),
      );
      expect(repository, isA<SupabaseRecommendationsRepository>());
    });

    testWidgets('keeps the in-memory repository for tests without a catalog', (
      tester,
    ) async {
      final repository = await pumpApp(tester, const NutriVisionApp());
      expect(repository, isA<InMemoryRecommendationsRepository>());
    });
  });
}
