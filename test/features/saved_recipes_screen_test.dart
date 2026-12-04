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
import 'package:nutrivision_capstone_project/features/recommendations/presentation/screens/saved_recipes_screen.dart';

// Saved Recipes (route `saved-recipes`).
// Plan: agents/tests/features/saved_recipes.md.

const _lemon = 'Lemon salmon & couscous';
const _chicken = 'Chicken & quinoa bowl';
const _chickpea = 'Roasted chickpea crunch';

/// Saved in this order, so the newest-first list matches the Figma frame.
const _figmaSaveOrder = [_chickpea, _chicken, _lemon];

Future<void> _flushUi(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.runAsync(
    () => Scrollable.ensureVisible(tester.element(finder), alignment: 0.5),
  );
  await tester.pump();
  await tester.tap(finder);
}

class _RecipesRepository extends InMemoryRecommendationsRepository {
  bool fail = false;

  @override
  Future<List<Recipe>> getRecommendedRecipes() async {
    if (fail) throw Exception('recipes unavailable');
    return super.getRecommendedRecipes();
  }
}

Future<void> _saveByTitle(
  InMemoryRecommendationsRepository repository,
  List<String> titles,
) async {
  final all = await repository.getRecommendedRecipes();
  for (final title in titles) {
    await repository.toggleSaveRecipe(
      all.firstWhere((r) => r.title == title).id,
    );
  }
}

Future<({RecommendationsBloc bloc, _RecipesRepository repository})> _open(
  WidgetTester tester, {
  List<String> saved = _figmaSaveOrder,
  bool fail = false,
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

  final repository = _RecipesRepository();
  final bloc = RecommendationsBloc(
    getRecommendedRecipes: GetRecommendedRecipes(repository),
    getRecipeDetails: GetRecipeDetails(repository),
    searchRecipes: SearchRecipes(repository),
    toggleSaveRecipe: ToggleSaveRecipe(repository),
    getSavedRecipes: GetSavedRecipes(repository),
  );
  addTearDown(bloc.close);
  await tester.runAsync(() async {
    await _saveByTitle(repository, saved);
    repository.fail = fail;
    bloc.add(const RecommendationsStarted());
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
        path: '/saved',
        name: 'saved-recipes',
        builder: (_, _) => const SavedRecipesScreen(),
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
  router.pushNamed('saved-recipes');
  await _flushUi(tester);
  return (bloc: bloc, repository: repository);
}

/// Titles of the recipe cards in on-screen order.
List<String> _cardOrder(WidgetTester tester) {
  final titles = [
    _lemon,
    _chicken,
    _chickpea,
  ].where((t) => find.text(t).evaluate().isNotEmpty).toList();
  titles.sort(
    (a, b) => tester
        .getTopLeft(find.text(a))
        .dy
        .compareTo(tester.getTopLeft(find.text(b)).dy),
  );
  return titles;
}

void main() {
  test('saved recipes come back most recently saved first', () async {
    SharedPreferences.setMockInitialValues({});
    final repository = InMemoryRecommendationsRepository();
    addTearDown(repository.dispose);
    await _saveByTitle(repository, _figmaSaveOrder);

    final saved = await repository.getSavedRecipes();
    expect(saved.map((r) => r.title), [_lemon, _chicken, _chickpea]);
    expect(saved.every((r) => r.isSaved), isTrue);
  });

  testWidgets('shows the Figma sections with the newest recipe featured', (
    tester,
  ) async {
    await _open(tester);

    // "Discover" also labels the bottom bar tab.
    expect(find.text('Discover'), findsNWidgets(2));
    expect(find.bySemanticsLabel('Back to Discover'), findsOneWidget);
    expect(find.text('Saved recipes'), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Saved recipes, current page')),
      isNot(containsSemantics(isButton: true)),
    );
    expect(find.text('Your little recipe book.'), findsOneWidget);
    expect(find.text('The good ones, ready when you are.'), findsOneWidget);
    expect(find.text('Search saved recipes'), findsOneWidget);
    expect(find.text('3 saved recipes'), findsOneWidget);
    expect(find.text('Recently saved'), findsOneWidget);
    expect(_cardOrder(tester), [_lemon, _chicken, _chickpea]);
    // The featured card shows the tagline.
    expect(find.textContaining('Fresh, bright'), findsOneWidget);
    for (final title in [_lemon, _chicken, _chickpea]) {
      expect(
        tester.getSemantics(
          find.bySemanticsLabel('Remove $title from saved recipes'),
        ),
        containsSemantics(isToggled: true, isButton: true),
      );
    }
  });

  testWidgets('search narrows the list and clears from the empty result', (
    tester,
  ) async {
    await _open(tester);

    await tester.enterText(find.byType(TextField), 'quinoa');
    await tester.pump();
    expect(find.text('1 saved recipe'), findsOneWidget);
    expect(_cardOrder(tester), [_chicken]);

    await tester.enterText(find.byType(TextField), 'pizza');
    await tester.pump();
    expect(find.text('No saved recipes match “pizza”'), findsOneWidget);
    await _tapVisible(tester, find.text('Clear search'));
    await tester.pump();
    expect(find.text('3 saved recipes'), findsOneWidget);
  });

  testWidgets('the sort menu reorders the list', (tester) async {
    await _open(tester);

    await tester.tap(find.text('Recently saved'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Name A–Z').last);
    await tester.pumpAndSettle();
    expect(find.text('Name A–Z'), findsOneWidget);
    expect(_cardOrder(tester), [_chicken, _lemon, _chickpea]);

    await tester.tap(find.text('Name A–Z'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lowest calories').last);
    await tester.pumpAndSettle();
    expect(_cardOrder(tester), [_chickpea, _lemon, _chicken]);
  });

  testWidgets('removing a bookmark drops the card without a toast', (
    tester,
  ) async {
    final harness = await _open(tester);

    await _tapVisible(
      tester,
      find.bySemanticsLabel('Remove $_chicken from saved recipes'),
    );
    await _flushUi(tester);

    expect(find.text('2 saved recipes'), findsOneWidget);
    expect(find.text(_chicken), findsNothing);
    expect(harness.bloc.state.savedRecipes.length, 2);
    expect(find.textContaining('Removed'), findsNothing);
  });

  testWidgets('a card opens its recipe details', (tester) async {
    final harness = await _open(tester);
    final lemon = harness.bloc.state.savedRecipes.first;

    await _tapVisible(tester, find.text(_lemon));
    await _flushUi(tester);

    expect(find.text('route:recipe-details:${lemon.id}'), findsOneWidget);
  });

  testWidgets('"Discover" returns to the previous screen', (tester) async {
    await _open(tester);

    await tester.tap(find.bySemanticsLabel('Back to Discover'));
    await _flushUi(tester);

    expect(find.text('Discover tab'), findsOneWidget);
  });

  testWidgets('no saved recipes offers "Explore recipes"', (tester) async {
    await _open(tester, saved: const []);

    expect(find.text('No saved recipes yet'), findsOneWidget);
    expect(find.text('Search saved recipes'), findsNothing);
    await _tapVisible(tester, find.text('Explore recipes'));
    await _flushUi(tester);

    expect(find.text('Discover tab'), findsOneWidget);
  });

  testWidgets('a failed load shows "Try again", which recovers', (
    tester,
  ) async {
    final harness = await _open(tester, fail: true);

    expect(find.text('Couldn’t load saved recipes'), findsOneWidget);
    harness.repository.fail = false;
    await _tapVisible(tester, find.text('Try again'));
    await _flushUi(tester);
    await _flushUi(tester);

    expect(find.text('3 saved recipes'), findsOneWidget);
  });

  group('no overflow', () {
    for (final size in const [Size(320, 568), Size(390, 844), Size(430, 932)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${size.width.toInt()}×${size.height.toInt()} @ $scale', (
          tester,
        ) async {
          await _open(tester, size: size, textScale: scale);
          expect(tester.takeException(), isNull);
        });
      }
    }
    testWidgets('empty 320×568 @ 1.3', (tester) async {
      await _open(
        tester,
        saved: const [],
        size: const Size(320, 568),
        textScale: 1.3,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
