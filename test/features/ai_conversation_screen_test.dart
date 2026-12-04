import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/core/theme/app_colors.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/data/repositories/in_memory_ai_assistant_repository.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/entities/ai_chat_message.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/usecases/clear_ai_chat_history.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/usecases/get_ai_chat_history.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/usecases/send_ai_message.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/presentation/bloc/ai_assistant_bloc.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/presentation/screens/ai_conversation_screen.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/presentation/widgets/ai_conversation_widgets.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/delete_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/get_recent_meals.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/save_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/bloc/meals_bloc.dart';
import 'package:nutrivision_capstone_project/core/widgets/app_meal_suggestion_card.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/get_recipe_details.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/get_recommended_recipes.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/get_saved_recipes.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/search_recipes.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/toggle_save_recipe.dart';
import 'package:nutrivision_capstone_project/features/recommendations/presentation/bloc/recommendations_bloc.dart';

// AI Conversation (route `ai-chat`). Plan: agents/tests/features/ai_conversation.md.

Future<void> _flushUi(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.runAsync(
    () => Scrollable.ensureVisible(tester.element(finder), alignment: 0.5),
  );
  await tester.pump();
  await tester.tap(finder);
}

/// Local assistant repository whose load or reply can fail on demand.
class _AssistantRepository extends InMemoryAiAssistantRepository {
  _AssistantRepository({super.recommendationsRepository});

  bool failLoad = false;
  bool failSend = false;
  final List<String> sent = [];

  /// When set, replies wait for it, keeping one "in flight".
  Completer<void>? replyGate;

  @override
  Future<List<AiChatMessage>> getHistory() {
    if (failLoad) throw Exception('storage offline');
    return super.getHistory();
  }

  @override
  Future<AiChatMessage> sendMessage(String prompt) {
    sent.add(prompt);
    if (failSend) throw Exception('model offline');
    final gate = replyGate;
    if (gate != null) {
      return gate.future.then((_) => super.sendMessage(prompt));
    }
    return super.sendMessage(prompt);
  }
}

class _Harness {
  _Harness(this.bloc, this.repository, this.meals, this.recipes);

  final AiAssistantBloc bloc;
  final _AssistantRepository repository;
  final MealsBloc meals;
  final RecommendationsBloc recipes;
}

Future<_Harness> _open(
  WidgetTester tester, {
  bool failLoad = false,
  String? prompt,
  Size size = const Size(390, 844),
  double textScale = 1.0,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final recipeRepository = InMemoryRecommendationsRepository();
  final recipes = RecommendationsBloc(
    getRecommendedRecipes: GetRecommendedRecipes(recipeRepository),
    getRecipeDetails: GetRecipeDetails(recipeRepository),
    searchRecipes: SearchRecipes(recipeRepository),
    toggleSaveRecipe: ToggleSaveRecipe(recipeRepository),
    getSavedRecipes: GetSavedRecipes(recipeRepository),
  );
  final repository = _AssistantRepository(
    recommendationsRepository: recipeRepository,
  )..failLoad = failLoad;
  final bloc = AiAssistantBloc(
    getHistory: GetAiChatHistory(repository),
    sendMessage: SendAiMessage(repository),
    clearHistory: ClearAiChatHistory(repository),
    repository: repository,
    minGap: Duration.zero,
  );
  final mealsRepository = InMemoryMealsRepository(seedDefaultIfEmpty: false);
  final meals = MealsBloc(
    getRecentMeals: GetRecentMeals(mealsRepository),
    saveMeal: SaveMeal(mealsRepository),
    deleteMeal: DeleteMeal(mealsRepository),
    mealsRepository: mealsRepository,
  );
  addTearDown(() async {
    await bloc.close();
    await recipes.close();
    await meals.close();
    repository.dispose();
  });
  await tester.runAsync(() async {
    recipes.add(const RecommendationsStarted());
    meals.add(const MealsStarted());
    await Future<void>.delayed(const Duration(milliseconds: 200));
  });

  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        name: 'discover',
        builder: (_, _) => const Scaffold(body: Text('Discover tab')),
      ),
      GoRoute(
        path: '/chat',
        name: 'ai-chat',
        builder: (_, state) =>
            AiConversationScreen(initialPrompt: state.uri.queryParameters['q']),
      ),
      GoRoute(
        path: '/stub/recipe-details',
        name: 'recipe-details',
        builder: (_, state) =>
            Text('route:recipe-details:${state.uri.queryParameters['id']}'),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider.value(value: bloc),
        BlocProvider.value(value: recipes),
        BlocProvider.value(value: meals),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    ),
  );
  router.pushNamed(
    'ai-chat',
    queryParameters: prompt == null ? const {} : {'q': prompt},
  );
  await _flushUi(tester);
  await _flushUi(tester);
  return _Harness(bloc, repository, meals, recipes);
}

/// Scrolls the lazily built conversation until [finder] is built and
/// visible.
Future<void> _scrollTo(
  WidgetTester tester,
  Finder finder, {
  double delta = 200,
}) async {
  await tester.scrollUntilVisible(
    finder,
    delta,
    scrollable: find
        .descendant(
          of: find.byType(AiConversationScreen),
          matching: find.byType(Scrollable),
        )
        .first,
  );
}

Future<void> _ask(WidgetTester tester, String prompt) async {
  final chip = find.bySemanticsLabel('Ask: $prompt');
  await _scrollTo(tester, chip);
  await _tapVisible(tester, chip);
  await _flushUi(tester);
  await _flushUi(tester);
}

void main() {
  testWidgets('a question from a tip fills the message box without sending', (
    tester,
  ) async {
    final harness = await _open(tester, prompt: 'How can I raise my protein?');

    expect(find.text('How can I raise my protein?'), findsOneWidget);
    expect(harness.repository.sent, isEmpty);
  });

  testWidgets('shows the intro, prompts and composer before a chat', (
    tester,
  ) async {
    await _open(tester);

    expect(find.text('Back'), findsOneWidget);
    expect(find.text('NutriVision AI'), findsOneWidget);
    expect(find.text('Let’s talk dinner.'), findsOneWidget);
    expect(find.text('AI assistant · Ideas that fit your day'), findsOneWidget);
    expect(find.textContaining('Hi! I’m your NutriVision AI.'), findsOneWidget);
    // No onboarding state in this harness.
    expect(find.text('Your saved preferences'), findsOneWidget);
    expect(find.text('TRY ASKING'), findsOneWidget);
    for (final prompt in AiConversationScreen.starterPrompts) {
      expect(find.text(prompt), findsOneWidget);
    }
    expect(find.text('Could you suggest another dinner?'), findsOneWidget);
    expect(
      find.text(
        'AI can make mistakes. Nutrition is estimated, not medical advice.',
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Send message'), findsOneWidget);
    // No conversation yet.
    expect(find.text('YOU'), findsNothing);
    expect(find.text('Start a new chat'), findsNothing);
  });

  testWidgets('a prompt chip sends it and shows the reply with a suggestion', (
    tester,
  ) async {
    final harness = await _open(tester);

    await _ask(tester, "What's for dinner?");

    final messages = harness.bloc.state.messages;
    expect(messages.length, 2);
    // The list scrolled to the reply; scroll back up to the question (a
    // green bubble without a "You" label since 2026-12-03).
    await _scrollTo(
      tester,
      find.bySemanticsLabel(RegExp('^You said')),
      delta: -200,
    );
    expect(find.text("What's for dinner?"), findsWidgets);
    // The day label no longer claims to read the food log.
    expect(find.textContaining('food log'), findsNothing);
    await _scrollTo(tester, find.text(messages.last.text));
    expect(find.textContaining('Always read the label'), findsOneWidget);
    expect(find.byType(AppMealSuggestionCard), findsOneWidget);
    expect(find.text('Suggested for you'), findsOneWidget);
    expect(find.text('For dinner'), findsOneWidget);
    expect(find.bySemanticsLabel('Add to diary'), findsOneWidget);
    expect(find.bySemanticsLabel('Suggest another dinner'), findsOneWidget);
    await _scrollTo(tester, find.text('Start a new chat'));
    expect(find.text('Start a new chat'), findsOneWidget);
  });

  // Owner request, 2026-12-03: a chat layout like messaging apps.
  group('chat layout', () {
    Finder bubbleColored(Finder text, Color color) => find.ancestor(
      of: text,
      matching: find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).color == color,
      ),
    );

    Future<void> send(WidgetTester tester, String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.tap(find.bySemanticsLabel('Send message'));
      await _flushUi(tester);
      await _flushUi(tester);
    }

    testWidgets('your message is green on the right, the reply grey on the '
        'left', (tester) async {
      final harness = await _open(tester);
      await send(tester, 'How much water today?');

      final mine = find.text('How much water today?');
      expect(bubbleColored(mine, AppColors.green), findsOneWidget);
      expect(tester.getRect(mine).right, greaterThan(300));
      expect(tester.widget<Text>(mine).textSpan?.style?.color, AppColors.cream);

      final reply = harness.bloc.state.messages.last.text;
      final replyText = find.textContaining(
        reply.substring(0, 12),
        findRichText: true,
      );
      await _scrollTo(tester, replyText);
      expect(bubbleColored(replyText.last, AppColors.chatGrey), findsOneWidget);
      expect(tester.getRect(replyText.last).left, lessThan(60));
    });

    testWidgets('a grey typing bubble shows on the left until the reply', (
      tester,
    ) async {
      final harness = await _open(tester);
      harness.repository.replyGate = Completer<void>();

      await tester.enterText(find.byType(TextField), 'Dinner ideas?');
      await tester.tap(find.bySemanticsLabel('Send message'));
      await tester.pump();
      // The sent message shows at once (owner report, 2026-12-04); the list
      // then scrolls down to the typing bubble under it.
      expect(find.text('Dinner ideas?'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      final pending = find.byType(AiReplyPendingBubble);
      expect(pending, findsOneWidget);
      expect(find.byType(AiTypingDots), findsOneWidget);
      final rect = tester.getRect(
        find.descendant(of: pending, matching: find.byType(Container)).first,
      );
      expect(rect.left, lessThan(60));
      expect(rect.width, lessThan(200));

      harness.repository.replyGate!.complete();
      await _flushUi(tester);
      await _flushUi(tester);
      expect(pending, findsNothing);
    });

    testWidgets('reopening the chat shows the latest message', (tester) async {
      final harness = await _open(tester);
      for (var i = 0; i < 5; i++) {
        await send(tester, 'Question number $i about protein');
      }
      expect(harness.bloc.state.messages.length, 10);

      final router = GoRouter.of(
        tester.element(find.byType(AiConversationScreen)),
      );
      router.pop();
      await _flushUi(tester);
      router.pushNamed('ai-chat');
      await _flushUi(tester);
      await _flushUi(tester);

      final position = tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(AiConversationScreen),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      expect(position.maxScrollExtent, greaterThan(0));
      expect(position.pixels, closeTo(position.maxScrollExtent, 1));
    });
  });

  testWidgets('typing and sending clears the field', (tester) async {
    final harness = await _open(tester);

    await tester.enterText(find.byType(TextField), 'How much water today?');
    await tester.tap(find.bySemanticsLabel('Send message'));
    await _flushUi(tester);
    await _flushUi(tester);

    expect(harness.bloc.state.messages.first.text, 'How much water today?');
    expect(find.text('How much water today?'), findsOneWidget); // bubble only
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, isEmpty);

    // An empty message is not sent.
    await tester.tap(find.bySemanticsLabel('Send message'));
    await _flushUi(tester);
    expect(harness.bloc.state.messages.length, 2);
  });

  testWidgets('"Suggest another" asks for a different recipe', (tester) async {
    final harness = await _open(tester);
    await _ask(tester, "What's for dinner?");
    final first = harness.bloc.state.messages.last.suggestedRecipeId;

    await _tapVisible(tester, find.bySemanticsLabel('Suggest another dinner'));
    await _flushUi(tester);
    await _flushUi(tester);

    final messages = harness.bloc.state.messages;
    expect(messages.length, 4);
    expect(messages[2].text, 'Could you suggest another dinner?');
    expect(messages.last.suggestedRecipeId, isNot(first));
    // Only the newest suggestion offers another one.
    expect(find.bySemanticsLabel('Suggest another dinner'), findsOneWidget);
  });

  testWidgets('"Add to diary" logs the suggestion and confirms', (
    tester,
  ) async {
    final harness = await _open(tester);
    await _ask(tester, "What's for dinner?");
    final recipeId = harness.bloc.state.messages.last.suggestedRecipeId;

    await _tapVisible(tester, find.bySemanticsLabel('Add to diary'));
    await _flushUi(tester);
    await _flushUi(tester);

    final saved = harness.meals.state.lastSavedMeal!;
    expect(saved.recipeId, recipeId);
    expect(saved.category, 'Dinner');
    expect(saved.servingLabel, contains('suggestion'));
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  testWidgets('the suggestion card opens its recipe', (tester) async {
    final harness = await _open(tester);
    await _ask(tester, "What's for dinner?");
    final recipeId = harness.bloc.state.messages.last.suggestedRecipeId;

    await _tapVisible(tester, find.text('Suggested for you'));
    await _flushUi(tester);

    expect(find.text('route:recipe-details:$recipeId'), findsOneWidget);
  });

  testWidgets('"Start a new chat" clears the conversation without a toast', (
    tester,
  ) async {
    final harness = await _open(tester);
    await _ask(tester, 'Hit my protein goal');

    await _scrollTo(tester, find.text('Start a new chat'));
    await _tapVisible(tester, find.text('Start a new chat'));
    await _flushUi(tester);

    expect(harness.bloc.state.messages, isEmpty);
    expect(find.text('YOU'), findsNothing);
    expect(find.textContaining('cleared'), findsNothing);
  });

  testWidgets('a failed reply shows an error toast without exception text', (
    tester,
  ) async {
    final harness = await _open(tester);
    harness.repository.failSend = true;

    await _ask(tester, 'Hit my protein goal');

    expect(find.text('Couldn’t get a reply. Try again.'), findsOneWidget);
    expect(find.textContaining('model offline'), findsNothing);
    expect(harness.bloc.state.isSending, isFalse);
    await _settleToasts(tester);
  });

  testWidgets('a failed load shows "Try again", which recovers', (
    tester,
  ) async {
    final harness = await _open(tester, failLoad: true);

    await _scrollTo(tester, find.text('Couldn’t load your conversation'));
    expect(find.textContaining('storage offline'), findsNothing);
    harness.repository.failLoad = false;
    await _tapVisible(tester, find.text('Try again'));
    await _flushUi(tester);

    expect(find.text('Try again'), findsNothing);
    expect(harness.bloc.state.status, AiAssistantStatus.ready);
  });

  testWidgets('"Back" returns to the previous screen', (tester) async {
    await _open(tester);

    await tester.tap(find.text('Back'));
    await _flushUi(tester);

    expect(find.text('Discover tab'), findsOneWidget);
  });

  group('no overflow', () {
    for (final size in const [Size(320, 568), Size(390, 844), Size(430, 932)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${size.width.toInt()}×${size.height.toInt()} @ $scale', (
          tester,
        ) async {
          await _open(tester, size: size, textScale: scale);
          expect(tester.takeException(), isNull);

          await _ask(tester, "What's for dinner?");
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
