import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/entities/recipe.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/get_recipe_details.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/get_recommended_recipes.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/get_saved_recipes.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/search_recipes.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/toggle_save_recipe.dart';
import 'package:nutrivision_capstone_project/features/recommendations/presentation/bloc/recommendations_bloc.dart';
import 'package:nutrivision_capstone_project/features/recommendations/presentation/screens/discover_screen.dart';
import 'package:nutrivision_capstone_project/features/recommendations/presentation/widgets/discover_widgets.dart';

// Discover tab (route `discover`). Plan: agents/tests/features/discover.md.

Future<void> _flushUi(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 60)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

/// Scrolls [finder] to the middle of the viewport, clear of the overlaid
/// header and navigation, then taps it.
Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.runAsync(
    () => Scrollable.ensureVisible(tester.element(finder), alignment: 0.5),
  );
  await tester.pump();
  await tester.tap(finder);
}

/// Recommendations repository that can fail or return nothing.
class _RecipesRepository extends InMemoryRecommendationsRepository {
  _RecipesRepository({this.fail = false, this.empty = false});

  bool fail;
  final bool empty;

  @override
  Future<List<Recipe>> getRecommendedRecipes() async {
    if (fail) throw Exception('recipes unavailable');
    if (empty) return const [];
    return super.getRecommendedRecipes();
  }
}

Future<RecommendationsBloc> _openDiscover(
  WidgetTester tester, {
  _RecipesRepository? repository,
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

  final repo = repository ?? _RecipesRepository();
  final bloc = RecommendationsBloc(
    getRecommendedRecipes: GetRecommendedRecipes(repo),
    getRecipeDetails: GetRecipeDetails(repo),
    searchRecipes: SearchRecipes(repo),
    toggleSaveRecipe: ToggleSaveRecipe(repo),
    getSavedRecipes: GetSavedRecipes(repo),
  );
  addTearDown(bloc.close);
  await tester.runAsync(() async {
    bloc.add(const RecommendationsStarted());
    await Future<void>.delayed(const Duration(milliseconds: 150));
  });

  final router = GoRouter(
    initialLocation: '/discover',
    routes: [
      GoRoute(
        path: '/discover',
        name: 'discover',
        builder: (_, _) => const DiscoverScreen(),
      ),
      for (final name in [
        'recipe-search',
        'saved-recipes',
        'ai-chat',
        'recipe-details',
      ])
        GoRoute(
          path: '/stub/$name',
          name: name,
          builder: (_, state) =>
              Text('route:$name:${state.uri.queryParameters['id'] ?? ''}'),
        ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    BlocProvider.value(
      value: bloc,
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
  await _flushUi(tester);
  return bloc;
}

void main() {
  testWidgets('shows the Figma sections with a short recipe preview', (
    tester,
  ) async {
    final bloc = await _openDiscover(tester);
    final featured = bloc.state.featuredRecipe!;

    expect(find.text('NutriVision'), findsOneWidget);
    expect(find.text('Saved recipes'), findsOneWidget);
    expect(find.text('A little inspiration.'), findsOneWidget);
    expect(find.text('Good food, made for your everyday.'), findsOneWidget);
    expect(find.text('Search recipes or ingredients'), findsOneWidget);
    expect(find.textContaining('listed ingredients'), findsOneWidget);
    expect(find.text('You might like these Meals'), findsOneWidget);
    expect(find.text(featured.title), findsOneWidget);
    expect(
      find.text('Est. ${featured.calories} kcal · ${featured.protein} protein'),
      findsOneWidget,
    );
    // Featured + two preview cards, each with one bookmark.
    expect(
      find.bySemanticsLabel(RegExp(r'^(Save |Remove .* from saved)')),
      findsNWidgets(1 + DiscoverScreen.previewCount),
    );
    expect(find.text('See all recipes'), findsOneWidget);
    expect(find.text('Chat with AI'), findsOneWidget);
    // The old long list is gone.
    expect(find.text('Everyday recipes'), findsNothing);
  });

  testWidgets('time and difficulty are not repeated', (tester) async {
    await _openDiscover(tester);

    expect(find.textContaining(RegExp(r'Easy · Easy')), findsNothing);
  });

  for (final (label, route) in [
    ('Saved recipes', 'saved-recipes'),
    ('Search recipes or ingredients', 'recipe-search'),
    ('See all recipes', 'recipe-search'),
    ('Chat with AI', 'ai-chat'),
  ]) {
    testWidgets('$label opens $route', (tester) async {
      await _openDiscover(tester);

      await _tapVisible(tester, find.text(label));
      await _flushUi(tester);

      expect(find.textContaining('route:$route:'), findsOneWidget);
    });
  }

  testWidgets('the filter icon opens recipe search', (tester) async {
    await _openDiscover(tester);

    await tester.tap(find.byTooltip('Search filters'));
    await _flushUi(tester);

    expect(find.textContaining('route:recipe-search:'), findsOneWidget);
  });

  testWidgets('a recipe card opens its details', (tester) async {
    final bloc = await _openDiscover(tester);
    final featured = bloc.state.featuredRecipe!;

    await _tapVisible(tester, find.text(featured.title));
    await _flushUi(tester);

    expect(find.text('route:recipe-details:${featured.id}'), findsOneWidget);
  });

  testWidgets('a bookmark toggles the saved state without a toast', (
    tester,
  ) async {
    final bloc = await _openDiscover(tester);
    final featured = bloc.state.featuredRecipe!;
    expect(featured.isSaved, isFalse);

    await _tapVisible(tester, find.bySemanticsLabel('Save ${featured.title}'));
    await _flushUi(tester);

    expect(bloc.state.featuredRecipe!.isSaved, isTrue);
    expect(
      find.bySemanticsLabel('Remove ${featured.title} from saved recipes'),
      findsOneWidget,
    );
    expect(find.text('Saved to favorites'), findsNothing);
  });

  testWidgets('no category chips under the search (owner, 2026-12-03)', (
    tester,
  ) async {
    await _openDiscover(tester);

    for (final chip in ['High Protein', 'Quick & Easy', 'Seafood']) {
      expect(find.widgetWithText(ChoiceChip, chip), findsNothing, reason: chip);
      expect(find.text(chip), findsNothing, reason: chip);
    }
    // The preference line stays.
    expect(find.byType(PreferenceNotice), findsOneWidget);
    expect(find.text('See all recipes'), findsOneWidget);
  });

  testWidgets('a failed load offers a retry that recovers', (tester) async {
    final repository = _RecipesRepository(fail: true);
    await _openDiscover(tester, repository: repository);

    expect(find.text('Couldn’t load recommendations'), findsOneWidget);
    repository.fail = false;
    await _tapVisible(tester, find.text('Try again'));
    await _flushUi(tester);

    expect(find.text('Couldn’t load recommendations'), findsNothing);
    expect(find.text('See all recipes'), findsOneWidget);
  });

  testWidgets('no recommendations shows the empty state', (tester) async {
    await _openDiscover(tester, repository: _RecipesRepository(empty: true));

    expect(find.text('No recipes match your preferences yet'), findsOneWidget);
    expect(find.text('Chat with AI'), findsOneWidget);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    await _openDiscover(tester, size: const Size(320, 568), textScale: 1.3);
    expect(tester.takeException(), isNull);
    await tester.runAsync(
      () => Scrollable.ensureVisible(
        tester.element(find.text('See all recipes')),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  for (final size in const [Size(320, 568), Size(390, 844), Size(430, 932)]) {
    testWidgets(
      'Chat with AI floats above the navigation and stays visible while '
      'scrolling (${size.width.toInt()}×${size.height.toInt()})',
      (tester) async {
        await _openDiscover(tester, size: size);
        final chat = find.bySemanticsLabel('Chat with AI');
        final screen = tester.getRect(find.byType(DiscoverScreen));

        Rect chatRect() => tester.getRect(chat);
        final before = chatRect();
        expect(screen.contains(before.center), isTrue);

        // Above the floating navigation, not overlapping it.
        final nav = tester.getRect(find.text('Home').last);
        expect(before.bottom, lessThan(nav.top));

        // Expanded at the top: the label is visible beside the icon.
        expect(before.width, greaterThan(before.height * 2));
        double labelOpacity() => tester
            .widget<Opacity>(
              find.descendant(
                of: find.byKey(const ValueKey('chatWithAiLabel')),
                matching: find.byType(Opacity),
              ),
            )
            .opacity;
        expect(labelOpacity(), 1);

        // Scrolling down collapses it to the icon circle, same anchor.
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -2000),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        final collapsed = chatRect();
        expect(collapsed.width, closeTo(collapsed.height, 0.5));
        expect(collapsed.right, closeTo(before.right, 0.5));
        expect(collapsed.bottom, closeTo(before.bottom, 0.5));
        expect(labelOpacity(), 0);
        expect(tester.takeException(), isNull);
        // The end of the list scrolls clear of the floating action.
        final seeAll = tester.getRect(find.text('See all recipes'));
        expect(seeAll.bottom, lessThan(before.top));

        // Collapsed it still opens the chat.
        await tester.tap(chat);
        await _flushUi(tester);
        expect(find.textContaining('route:ai-chat:'), findsOneWidget);
      },
    );

    testWidgets('Chat with AI expands again when scrolling up '
        '(${size.width.toInt()}×${size.height.toInt()})', (tester) async {
      await _openDiscover(tester, size: size);
      final chat = find.bySemanticsLabel('Chat with AI');
      final before = tester.getRect(chat);
      final list = find.byType(SingleChildScrollView).first;

      await tester.drag(list, const Offset(0, -600));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getRect(chat).width, lessThan(before.width));

      await tester.drag(list, const Offset(0, 120));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getRect(chat), before);
      expect(tester.takeException(), isNull);
    });
  }
}
