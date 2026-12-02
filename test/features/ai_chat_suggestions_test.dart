import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/core/widgets/app_meal_suggestion_card.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/data/services/ai_recipe_ranker.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/entities/ai_chat_message.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/usecases/clear_ai_chat_history.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/usecases/get_ai_chat_history.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/usecases/send_ai_message.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/presentation/bloc/ai_assistant_bloc.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/presentation/screens/ai_conversation_screen.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/delete_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/get_recent_meals.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/save_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/bloc/meals_bloc.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/entities/recipe.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/entities/recipe_ingredient.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/get_recipe_details.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/get_recommended_recipes.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/get_saved_recipes.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/search_recipes.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/toggle_save_recipe.dart';
import 'package:nutrivision_capstone_project/features/recommendations/presentation/bloc/recommendations_bloc.dart';

/// Chat suggestions: a reply can recommend several recipes, each shown as its
/// own card, and the labels say whether the AI or the built-in assistant
/// answered.
void main() {
  group('AiChatMessage', () {
    test('keeps several recipes and the source through JSON', () {
      final message = AiChatMessage(
        id: 'a1',
        sender: AiChatSender.assistant,
        text: 'Try these.',
        timestamp: DateTime(2026, 12, 2, 19),
        suggestedRecipeIds: const ['r1', 'r2', 'r3'],
        source: AiReplySource.ai,
      );

      final restored = AiChatMessage.fromJson(message.toJson());

      expect(restored.suggestedRecipeIds, ['r1', 'r2', 'r3']);
      expect(restored.suggestedRecipeId, 'r1');
      expect(restored.source, AiReplySource.ai);
      expect(restored.fromAi, isTrue);
    });

    test('a message saved before this change is still read', () {
      final restored = AiChatMessage.fromJson({
        'id': 'old',
        'sender': 'assistant',
        'text': 'Old reply',
        'timestamp': '2026-11-30T10:00:00.000',
        'suggestedRecipeId': 'r9',
      });

      expect(restored.suggestedRecipeIds, ['r9']);
      expect(restored.source, AiReplySource.local);
      expect(restored.fromAi, isFalse);
    });
  });

  group('AiRecipeRanker', () {
    Recipe recipe(
      String id,
      String title, {
      Set<String> mealTypes = const {'Dinner'},
      int calories = 500,
      List<String> ingredients = const [],
    }) => Recipe(
      id: id,
      title: title,
      description: '',
      totalTime: '',
      difficulty: '',
      proteinPerServing: '',
      calories: calories,
      protein: '30 g',
      carbs: '40 g',
      fat: '10 g',
      imageUrl: '',
      ingredients: [
        for (final name in ingredients)
          RecipeIngredient(name: name, amount: '1'),
      ],
      steps: const [],
      prepTime: '',
      cookTime: '',
      mealTypes: mealTypes,
    );

    test('a question about chicken ranks chicken recipes first', () {
      final ranked = AiRecipeRanker.rank(
        [
          recipe('a', 'Lentil soup'),
          recipe('b', 'Chicken bowl'),
          recipe('c', 'Tofu stir fry', ingredients: ['chicken stock']),
        ],
        question: 'I want something with chicken',
        slot: 'Dinner',
        remainingKcal: 800,
      );

      expect(ranked.map((r) => r.id).take(2), ['b', 'c']);
    });

    test('a slot named in the question beats the current hour', () {
      final ranked = AiRecipeRanker.rank(
        [
          recipe('dinner', 'Steak', mealTypes: {'Dinner'}),
          recipe('breakfast', 'Oat bowl', mealTypes: {'Breakfast'}),
        ],
        question: 'any breakfast ideas?',
        slot: 'Dinner',
        remainingKcal: 800,
      );

      expect(ranked.first.id, 'breakfast');
    });

    test('recipes over the remaining calories rank lower', () {
      final ranked = AiRecipeRanker.rank(
        [
          recipe('big', 'Big plate', calories: 1200),
          recipe('fit', 'Light plate', calories: 300),
        ],
        question: 'dinner',
        slot: 'Dinner',
        remainingKcal: 400,
      );

      expect(ranked.first.id, 'fit');
    });

    test('the limit is respected', () {
      final many = [for (var i = 0; i < 30; i++) recipe('r$i', 'Dish $i')];

      expect(
        AiRecipeRanker.rank(
          many,
          question: 'dinner',
          slot: 'Dinner',
          remainingKcal: 800,
          limit: 16,
        ),
        hasLength(16),
      );
    });

    test('slots are read from English and Arabic, and from the hour', () {
      expect(AiRecipeRanker.slotFromQuestion('What for lunch?'), 'Lunch');
      expect(AiRecipeRanker.slotFromQuestion('عايزة فطار خفيف'), 'Breakfast');
      expect(AiRecipeRanker.slotFromQuestion('اقترح عشاء'), 'Dinner');
      expect(AiRecipeRanker.slotFromQuestion('وجبة خفيفة'), 'Snack');
      expect(AiRecipeRanker.slotFromQuestion('hello'), isNull);

      expect(AiRecipeRanker.slotForTime(DateTime(2026, 1, 1, 8)), 'Breakfast');
      expect(AiRecipeRanker.slotForTime(DateTime(2026, 1, 1, 13)), 'Lunch');
      expect(AiRecipeRanker.slotForTime(DateTime(2026, 1, 1, 19)), 'Dinner');
      expect(AiRecipeRanker.slotForTime(DateTime(2026, 1, 1, 3)), 'Late night');
      expect(AiRecipeRanker.recipeSlotFor('Late night'), 'Snack');
    });
  });

  group('AiAssistantBloc send limits', () {
    late DateTime now;
    late _ScriptedAssistant repository;
    late AiAssistantBloc bloc;
    int sent() => repository.sendCalls;

    AiAssistantBloc build({int maxPerMinute = 10}) {
      repository = _ScriptedAssistant(const []);
      return AiAssistantBloc(
        getHistory: GetAiChatHistory(repository),
        sendMessage: SendAiMessage(repository),
        clearHistory: ClearAiChatHistory(repository),
        repository: repository,
        minGap: const Duration(seconds: 2),
        maxPerMinute: maxPerMinute,
        clock: () => now,
      );
    }

    setUp(() {
      now = DateTime(2026, 12, 2, 12);
    });

    tearDown(() => bloc.close());

    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    test(
      'a message sent too soon after the last is refused with a message',
      () async {
        bloc = build();
        bloc.add(const AiMessageSubmitted('First'));
        await settle();
        expect(sent(), 1);

        now = now.add(const Duration(milliseconds: 500));
        bloc.add(const AiMessageSubmitted('Second'));
        await settle();

        expect(sent(), 1);
        expect(bloc.state.errorMessage, AiAssistantBloc.tooFastMessage);

        now = now.add(const Duration(seconds: 3));
        bloc.add(const AiMessageSubmitted('Third'));
        await settle();
        expect(sent(), 2);
      },
    );

    test('at most the allowed number of messages go out in a minute', () async {
      bloc = build(maxPerMinute: 3);
      for (var i = 0; i < 5; i++) {
        bloc.add(AiMessageSubmitted('Message $i'));
        await settle();
        now = now.add(const Duration(seconds: 3));
      }

      expect(sent(), 3);
      expect(bloc.state.errorMessage, AiAssistantBloc.tooFastMessage);

      now = now.add(const Duration(minutes: 1));
      bloc.add(const AiMessageSubmitted('Later'));
      await settle();
      expect(sent(), 4);
    });
  });

  group('suggestion cards in the chat', () {
    late InMemoryRecommendationsRepository recipeRepository;
    late MealsBloc meals;
    late InMemoryMealsRepository mealsRepository;

    Future<void> open(WidgetTester tester, List<AiChatMessage> history) async {
      tester.view.physicalSize = const Size(390, 3200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      recipeRepository = InMemoryRecommendationsRepository();
      final recommendations = RecommendationsBloc(
        getRecommendedRecipes: GetRecommendedRecipes(recipeRepository),
        getRecipeDetails: GetRecipeDetails(recipeRepository),
        searchRecipes: SearchRecipes(recipeRepository),
        toggleSaveRecipe: ToggleSaveRecipe(recipeRepository),
        getSavedRecipes: GetSavedRecipes(recipeRepository),
      );
      mealsRepository = InMemoryMealsRepository(seedDefaultIfEmpty: false);
      meals = MealsBloc(
        getRecentMeals: GetRecentMeals(mealsRepository),
        saveMeal: SaveMeal(mealsRepository),
        deleteMeal: DeleteMeal(mealsRepository),
        mealsRepository: mealsRepository,
      );
      final assistant = _ScriptedAssistant(history);
      final ai = AiAssistantBloc(
        getHistory: GetAiChatHistory(assistant),
        sendMessage: SendAiMessage(assistant),
        clearHistory: ClearAiChatHistory(assistant),
        repository: assistant,
        minGap: Duration.zero,
      );
      addTearDown(() async {
        await ai.close();
        await recommendations.close();
        await meals.close();
      });
      await tester.runAsync(() async {
        recommendations.add(const RecommendationsStarted());
        meals.add(const MealsStarted());
        ai.add(const AiAssistantStarted());
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: ai),
            BlocProvider.value(value: recommendations),
            BlocProvider.value(value: meals),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const AiConversationScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
    }

    AiChatMessage reply(
      String id,
      List<String> ids, {
      required AiReplySource source,
      String text = 'Here are some ideas.',
    }) => AiChatMessage(
      id: id,
      sender: AiChatSender.assistant,
      text: text,
      timestamp: DateTime.now(),
      suggestedRecipeIds: ids,
      source: source,
    );

    AiChatMessage question(String id, String text) => AiChatMessage(
      id: id,
      sender: AiChatSender.user,
      text: text,
      timestamp: DateTime.now(),
    );

    testWidgets('an AI reply with three recipes shows three cards', (
      tester,
    ) async {
      recipeRepository = InMemoryRecommendationsRepository();
      final ids = [
        for (final r in (await tester.runAsync(
          recipeRepository.getRecommendedRecipes,
        ))!.take(3))
          r.id,
      ];
      await open(tester, [
        question('u1', 'Dinner ideas?'),
        reply('a1', ids, source: AiReplySource.ai),
      ]);

      expect(find.byType(AppMealSuggestionCard), findsNWidgets(3));
      expect(find.text('AI suggestion'), findsNWidgets(3));
      expect(find.text('Suggested for you'), findsNothing);
      // The built-in-assistant note is only for its own replies.
      expect(find.textContaining('built-in assistant'), findsNothing);
      // "Suggest another" is offered once, on the last card.
      expect(find.bySemanticsLabel(RegExp('^Suggest another')), findsOneWidget);
    });

    testWidgets('a built-in reply says so and is not labeled AI', (
      tester,
    ) async {
      recipeRepository = InMemoryRecommendationsRepository();
      final id = (await tester.runAsync(
        recipeRepository.getRecommendedRecipes,
      ))!.first.id;
      await open(tester, [
        question('u1', 'Dinner?'),
        reply('a1', [id], source: AiReplySource.local),
      ]);

      expect(find.byType(AppMealSuggestionCard), findsOneWidget);
      expect(find.text('Suggested for you'), findsOneWidget);
      expect(find.text('AI suggestion'), findsNothing);
      expect(find.textContaining('built-in assistant'), findsOneWidget);
    });

    testWidgets('an AI reply naming no recipe shows no card and no note', (
      tester,
    ) async {
      await open(tester, [
        question('u1', 'What is protein?'),
        reply(
          'a1',
          const [],
          source: AiReplySource.ai,
          text: 'Protein builds muscle.',
        ),
      ]);

      expect(find.byType(AppMealSuggestionCard), findsNothing);
      expect(find.text('Protein builds muscle.'), findsOneWidget);
      expect(find.textContaining('built-in assistant'), findsNothing);
    });

    testWidgets('each card adds its own recipe to the diary', (tester) async {
      recipeRepository = InMemoryRecommendationsRepository();
      final all = (await tester.runAsync(
        recipeRepository.getRecommendedRecipes,
      ))!;
      final ids = [for (final r in all.take(3)) r.id];
      await open(tester, [
        question('u1', 'Dinner ideas?'),
        reply('a1', ids, source: AiReplySource.ai),
      ]);

      final add = find.text('Add to diary');
      expect(add, findsNWidgets(3));
      await Scrollable.ensureVisible(tester.element(add.at(1)), alignment: .5);
      await tester.pump();
      await tester.tap(add.at(1));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pump(const Duration(milliseconds: 500));

      final saved = await tester.runAsync(
        () => mealsRepository.getMealsForDate(DateTime.now()),
      );
      expect(saved, hasLength(1));
      expect(saved!.single.id, 'chat-suggestion-a1-1');
      expect(saved.single.recipeId, ids[1]);
      expect(saved.single.servingLabel, contains('AI suggestion'));
    });
  });
}

/// An assistant whose history is given and whose replies are not needed.
class _ScriptedAssistant implements AiAssistantRepository {
  _ScriptedAssistant(this._history);

  final List<AiChatMessage> _history;
  int sendCalls = 0;
  final _controller = StreamController<List<AiChatMessage>>.broadcast();

  @override
  Stream<List<AiChatMessage>> get messagesStream => _controller.stream;

  @override
  Future<void> initialize() async {}

  @override
  Future<List<AiChatMessage>> getHistory() async => List.of(_history);

  @override
  Future<AiChatMessage> sendMessage(String prompt) async {
    sendCalls++;
    return AiChatMessage(
      id: 'x',
      sender: AiChatSender.assistant,
      text: 'ok',
      timestamp: DateTime.now(),
    );
  }

  @override
  Future<void> clearHistory() async => _history.clear();
}
