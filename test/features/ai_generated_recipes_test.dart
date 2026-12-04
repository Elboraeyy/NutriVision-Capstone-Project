import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/data/datasources/ai_chat_remote_data_source.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/data/models/ai_chat_request.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/data/repositories/in_memory_ai_assistant_repository.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/entities/ai_chat_message.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/entities/ai_generated_recipe.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/usecases/clear_ai_chat_history.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/usecases/get_ai_chat_history.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/usecases/send_ai_message.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/presentation/bloc/ai_assistant_bloc.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/presentation/screens/ai_conversation_screen.dart';
import 'package:nutrivision_capstone_project/features/auth/data/repositories/in_memory_auth_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/delete_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/get_recent_meals.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/save_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/bloc/meals_bloc.dart';
import 'package:nutrivision_capstone_project/features/onboarding/data/repositories/in_memory_onboarding_repository.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/entities/onboarding_profile.dart';
import 'package:nutrivision_capstone_project/features/profile/data/repositories/in_memory_profile_repository.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/entities/profile_settings.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/entities/recipe.dart';
import 'package:nutrivision_capstone_project/features/recommendations/presentation/screens/recipe_details_screen.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/get_recipe_details.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/get_recommended_recipes.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/get_saved_recipes.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/search_recipes.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/toggle_save_recipe.dart';
import 'package:nutrivision_capstone_project/features/recommendations/presentation/bloc/recommendations_bloc.dart';

/// Recipes the AI writes itself: complete (ingredients with quantities and
/// steps), named in the reply, free of the user's allergens, labelled as
/// AI-generated, and never mixed into the catalog.
void main() {
  Map<String, Object?> raw({
    String title = 'Lemon Herb Chicken and Rice',
    List<Map<String, String>>? ingredients,
    List<String>? steps,
    int calories = 520,
  }) => {
    'title': title,
    'description': 'Simple and filling.',
    'servings': 2,
    'calories': calories,
    'proteinG': 40,
    'carbsG': 55,
    'fatG': 14,
    'mealTypes': ['Dinner'],
    'ingredients':
        ingredients ??
        [
          {'name': 'chicken breast', 'quantity': '300 g'},
          {'name': 'rice', 'quantity': '1 cup'},
        ],
    'steps': steps ?? ['Cook the rice.', 'Pan-fry the chicken and serve.'],
  };

  AiGeneratedRecipe recipe({
    String title = 'Lemon Herb Chicken and Rice',
    List<Map<String, String>>? ingredients,
  }) =>
      AiGeneratedRecipe.tryParse(raw(title: title, ingredients: ingredients))!;

  group('AiGeneratedRecipe.tryParse', () {
    test('reads a complete recipe and survives JSON', () {
      final parsed = recipe();
      final again = AiGeneratedRecipe.tryParse(parsed.toJson())!;

      expect(again.title, 'Lemon Herb Chicken and Rice');
      expect(again.ingredients.map((i) => i.quantity), ['300 g', '1 cup']);
      expect(again.steps, hasLength(2));
      expect(again.mealTypes, ['Dinner']);
    });

    test('rejects missing steps, quantities, or silly numbers', () {
      expect(AiGeneratedRecipe.tryParse(raw(steps: ['Only one.'])), isNull);
      expect(
        AiGeneratedRecipe.tryParse(
          raw(
            ingredients: [
              {'name': 'rice', 'quantity': ''},
              {'name': 'egg', 'quantity': '1'},
            ],
          ),
        ),
        isNull,
      );
      expect(AiGeneratedRecipe.tryParse(raw(calories: -3)), isNull);
      expect(AiGeneratedRecipe.tryParse('nope'), isNull);
    });

    test('detects allergens from the ingredient names', () {
      final withEgg = recipe(
        ingredients: [
          {'name': 'eggs', 'quantity': '2'},
          {'name': 'rice', 'quantity': '1 cup'},
        ],
      );

      expect(withEgg.allergens, contains('Eggs'));
    });
  });

  group('the assistant repository', () {
    late InMemoryAuthRepository auth;
    late InMemoryKeyValueStore store;
    late InMemoryOnboardingRepository onboarding;
    late InMemoryProfileRepository profile;
    late _Remote remote;
    late InMemoryAiAssistantRepository ai;

    setUp(() async {
      auth = InMemoryAuthRepository();
      store = InMemoryKeyValueStore();
      onboarding = InMemoryOnboardingRepository(
        store: store,
        authRepository: auth,
      );
      profile = InMemoryProfileRepository(store: store, authRepository: auth);
      remote = _Remote();
      ai = InMemoryAiAssistantRepository(
        store: store,
        authRepository: auth,
        onboardingRepository: onboarding,
        recommendationsRepository: InMemoryRecommendationsRepository(
          store: store,
          authRepository: auth,
        ),
        profileRepository: profile,
        remote: remote,
      );
      await auth.signIn(email: 'maya@test.com', password: 'Password1');
      await Future<void>.delayed(Duration.zero);
      await profile.saveSettings(const ProfileSettings(allowAiContext: true));
      await onboarding.initialize();
      await onboarding.saveDraft(const OnboardingProfile(allergies: {'Eggs'}));
    });

    tearDown(() => ai.dispose());

    test('a generated recipe becomes part of the reply', () async {
      remote.next = AiRemoteReply(
        text: 'Try Lemon Herb Chicken and Rice tonight.',
        generatedRecipes: [recipe()],
      );

      final reply = await ai.sendMessage('Invent a chicken dinner');

      expect(reply.generatedRecipes.map((r) => r.title), [
        'Lemon Herb Chicken and Rice',
      ]);
      final saved = (await ai.getHistory()).last;
      expect(saved.generatedRecipes.single.steps, hasLength(2));
    });

    test('a title in another language than the reply is still shown', () async {
      remote.next = AiRemoteReply(
        text: 'Here is the koshari recipe.',
        generatedRecipes: [recipe(title: 'Koshari')],
      );

      final reply = await ai.sendMessage('I want a koshari recipe');

      expect(reply.generatedRecipes.map((r) => r.title), ['Koshari']);
    });

    test(
      'a generated recipe with the user allergen is removed with a note',
      () async {
        remote.next = AiRemoteReply(
          text: 'Try Egg Fried Rice tonight.',
          generatedRecipes: [
            recipe(
              title: 'Egg Fried Rice',
              ingredients: [
                {'name': 'eggs', 'quantity': '2'},
                {'name': 'rice', 'quantity': '1 cup'},
              ],
            ),
          ],
        );

        final reply = await ai.sendMessage('Invent a rice dish');

        expect(reply.generatedRecipes, isEmpty);
        expect(reply.text, contains('left out a recipe'));
        expect(reply.text, contains('Eggs'));
      },
    );

    // Owner report, 2026-12-04: "It avoids all tomato, milk, and egg
    // ingredients" was read as mentioning eggs, so the pizza recipe card was
    // removed and a wrong allergy note added.
    for (final sentence in const [
      'It avoids all tomato, milk, and egg ingredients.',
      'It is free from eggs and milk.',
      'It contains no milk or eggs.',
      'Made without dairy, eggs or nuts.',
    ]) {
      test('"$sentence" keeps the safe recipe card and adds no note', () async {
        remote.next = AiRemoteReply(
          text: 'Here is an allergy-friendly Pesto Veggie Pizza. $sentence',
          generatedRecipes: [recipe(title: 'Pesto Veggie Pizza')],
        );

        final reply = await ai.sendMessage('Pizza without my allergens');

        expect(reply.generatedRecipes.map((r) => r.title), [
          'Pesto Veggie Pizza',
        ]);
        expect(reply.text, isNot(contains('on your allergy list')));
      });
    }

    test('a reply that does suggest eggs still gets the note', () async {
      remote.next = AiRemoteReply(
        text: 'Have scrambled eggs on toast for breakfast.',
      );

      final reply = await ai.sendMessage('Breakfast idea?');

      expect(reply.text, contains('Eggs, which is on your allergy list'));
    });

    test('at most two generated recipes, once each', () async {
      remote.next = AiRemoteReply(
        text: 'Recipe A, Recipe B and Recipe C.',
        generatedRecipes: [
          recipe(title: 'Recipe A'),
          recipe(title: 'Recipe A'),
          recipe(title: 'Recipe B'),
          recipe(title: 'Recipe C'),
        ],
      );

      final reply = await ai.sendMessage('Invent three dishes');

      expect(reply.generatedRecipes.map((r) => r.title), [
        'Recipe A',
        'Recipe B',
      ]);
    });

    test('a built-in reply never has generated recipes', () async {
      remote.error = const AiChatUnavailableException('timeout');

      final reply = await ai.sendMessage('Invent a dinner');

      expect(reply.generatedRecipes, isEmpty);
      expect(reply.source, AiReplySource.local);
    });
  });

  group('the chat screen', () {
    Future<void> pumpChat(
      WidgetTester tester,
      AiChatMessage reply, {
      RecommendationsBloc? recipes,
    }) async {
      final assistant = _ScriptedAssistant([reply]);
      final ai = AiAssistantBloc(
        getHistory: GetAiChatHistory(assistant),
        sendMessage: SendAiMessage(assistant),
        clearHistory: ClearAiChatHistory(assistant),
        repository: assistant,
        minGap: Duration.zero,
      );
      final mealsRepository = InMemoryMealsRepository(
        seedDefaultIfEmpty: false,
      );
      final meals = MealsBloc(
        getRecentMeals: GetRecentMeals(mealsRepository),
        saveMeal: SaveMeal(mealsRepository),
        deleteMeal: DeleteMeal(mealsRepository),
        mealsRepository: mealsRepository,
      );
      addTearDown(() async {
        await ai.close();
        await meals.close();
      });
      tester.view.physicalSize = const Size(390, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        meals.add(const MealsStarted());
        ai.add(const AiAssistantStarted());
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => MultiBlocProvider(
              providers: [
                BlocProvider.value(value: ai),
                BlocProvider.value(value: meals),
                if (recipes != null) BlocProvider.value(value: recipes),
              ],
              child: const AiConversationScreen(),
            ),
          ),
          GoRoute(
            path: '/recommendations/recipe',
            name: 'recipe-details',
            builder: (context, state) => RecipeDetailsScreen(
              recipeId: state.uri.queryParameters['id'],
              previewRecipe: state.extra is Recipe
                  ? state.extra! as Recipe
                  : null,
            ),
          ),
        ],
      );
      await tester.pumpWidget(
        MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      );
      await tester.pump(const Duration(milliseconds: 500));
    }

    AiChatMessage generatedReply() => AiChatMessage(
      id: 'a1',
      sender: AiChatSender.assistant,
      text: 'Try Lemon Herb Chicken and Rice tonight.',
      timestamp: DateTime(2026, 12, 2, 19),
      source: AiReplySource.ai,
      generatedRecipes: [recipe()],
    );

    testWidgets('shows an AI-generated card that opens ingredients and steps', (
      tester,
    ) async {
      await pumpChat(tester, generatedReply());

      expect(find.text('AI-generated recipe'), findsOneWidget);

      final title = find.text('Lemon Herb Chicken and Rice');
      await tester.ensureVisible(title.last);
      await tester.tap(title.last);
      await tester.pumpAndSettle();

      // Ingredient names start with a capital (owner request, 2026-12-04).
      expect(find.text('Chicken breast'), findsOneWidget);
      expect(find.text('chicken breast'), findsNothing);
      expect(find.text('Pan-fry the chicken and serve.'), findsOneWidget);
      // Not in the catalog: no saving or planning from this screen.
      expect(find.text('Add to Meal Plan'), findsNothing);
    });

    // Owner request, 2026-12-04: ideas are a mix that favours the AI's own
    // recipes, so those cards come before catalog ones.
    testWidgets('AI-written recipe cards come before catalog cards', (
      tester,
    ) async {
      final catalog = InMemoryRecommendationsRepository(
        initialRecipes: const [
          Recipe(
            id: 'cat-1',
            title: 'Greek Yogurt Bowl',
            description: '',
            totalTime: '',
            difficulty: '',
            proteinPerServing: '20 g protein',
            calories: 300,
            protein: '20 g',
            carbs: '30 g',
            fat: '8 g',
            imageUrl: '',
            ingredients: [],
            steps: [],
            prepTime: '',
            cookTime: '',
            allergens: {'Milk'},
            mealTypes: {'Breakfast'},
          ),
        ],
      );
      final recipes = RecommendationsBloc(
        getRecommendedRecipes: GetRecommendedRecipes(catalog),
        getRecipeDetails: GetRecipeDetails(catalog),
        searchRecipes: SearchRecipes(catalog),
        toggleSaveRecipe: ToggleSaveRecipe(catalog),
        getSavedRecipes: GetSavedRecipes(catalog),
      );
      addTearDown(recipes.close);
      recipes.add(const RecommendationsStarted());
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      final saved = recipes.state.recipes.first;

      await pumpChat(
        tester,
        AiChatMessage(
          id: 'a1',
          sender: AiChatSender.assistant,
          text: 'Try ${saved.title} or Lemon Herb Chicken and Rice.',
          timestamp: DateTime(2026, 12, 2, 19),
          source: AiReplySource.ai,
          suggestedRecipeIds: [saved.id],
          generatedRecipes: [recipe()],
        ),
        recipes: recipes,
      );

      final aiCard = tester.getRect(find.text('AI-generated recipe'));
      final catalogCard = tester.getRect(find.text('AI suggestion'));
      expect(aiCard.top, lessThan(catalogCard.top));
    });
  });
}

class _Remote implements AiChatRemoteDataSource {
  AiRemoteReply? next;
  AiChatUnavailableException? error;

  @override
  Future<AiRemoteReply> ask(AiChatRequest request) async {
    final failure = error;
    if (failure != null) throw failure;
    return next!;
  }
}

/// An assistant whose history is given.
class _ScriptedAssistant implements AiAssistantRepository {
  _ScriptedAssistant(this._history);

  final List<AiChatMessage> _history;
  final _controller = StreamController<List<AiChatMessage>>.broadcast();

  @override
  Stream<List<AiChatMessage>> get messagesStream => _controller.stream;

  @override
  Future<void> initialize() async {}

  @override
  Future<List<AiChatMessage>> getHistory() async => List.of(_history);

  @override
  Future<AiChatMessage> sendMessage(String prompt) async => AiChatMessage(
    id: 'x',
    sender: AiChatSender.assistant,
    text: 'ok',
    timestamp: DateTime.now(),
  );

  @override
  Future<void> clearHistory() async => _history.clear();
}
