import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/app/router/app_router.dart';
import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/features/home/data/repositories/in_memory_home_repository.dart';
import 'package:nutrivision_capstone_project/features/home/domain/entities/home_dashboard.dart';
import 'package:nutrivision_capstone_project/features/home/domain/repositories/home_repository.dart';
import 'package:nutrivision_capstone_project/features/home/domain/usecases/get_home_dashboard.dart';
import 'package:nutrivision_capstone_project/features/home/domain/usecases/swap_home_suggestion.dart';
import 'package:nutrivision_capstone_project/features/home/presentation/bloc/home_bloc.dart';
import 'package:nutrivision_capstone_project/features/home/presentation/screens/home_screen.dart';
import 'package:nutrivision_capstone_project/features/onboarding/data/repositories/in_memory_onboarding_repository.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/entities/onboarding_profile.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/main.dart';

// Home AI suggestion "Swap". Plan: agents/tests/features/home_suggestion_swap.md.

class _FailingSwapRepository implements HomeRepository {
  _FailingSwapRepository(this._inner);

  final HomeRepository _inner;

  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<HomeDashboard> getDashboard() => _inner.getDashboard();

  @override
  Future<HomeDashboard> swapSuggestion() async =>
      throw Exception('recommendations offline');
}

Future<void> _flushUi(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 60)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  group('InMemoryHomeRepository.swapSuggestion', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('rotates to a different suggestion each time', () async {
      final store = SharedPreferencesKeyValueStore();
      final repository = InMemoryHomeRepository(
        recommendationsRepository: InMemoryRecommendationsRepository(
          store: store,
        ),
      );
      final first = (await repository.getDashboard()).suggestion!;
      final second = (await repository.swapSuggestion()).suggestion!;
      final third = (await repository.swapSuggestion()).suggestion!;

      expect(second.recipeId, isNot(first.recipeId));
      expect(third.recipeId, isNot(second.recipeId));
      // The swapped suggestion stays until the next swap.
      expect(
        (await repository.getDashboard()).suggestion!.recipeId,
        third.recipeId,
      );
    });

    test('never suggests a recipe with the user allergens', () async {
      final store = SharedPreferencesKeyValueStore();
      final onboarding = InMemoryOnboardingRepository(store: store);
      await onboarding.complete(
        const OnboardingProfile(
          goal: 'Eat healthier',
          allergies: {'Fish', 'Dairy'},
          isCompleted: true,
        ),
      );
      final recipes = InMemoryRecommendationsRepository(
        store: store,
        onboardingRepository: onboarding,
      );
      final repository = InMemoryHomeRepository(
        onboardingRepository: onboarding,
        recommendationsRepository: recipes,
      );

      for (var i = 0; i < 8; i++) {
        final suggestion = (await repository.swapSuggestion()).suggestion!;
        final recipe = await recipes.getRecipeById(suggestion.recipeId);
        expect(
          recipe!.isSafeFor(const {'Fish', 'Dairy'}),
          isTrue,
          reason: suggestion.title,
        );
      }
    });
  });

  group('HomeBloc', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('HomeSuggestionSwapRequested replaces the suggestion', () async {
      final repository = InMemoryHomeRepository(
        recommendationsRepository: InMemoryRecommendationsRepository(
          store: SharedPreferencesKeyValueStore(),
        ),
      );
      final bloc = HomeBloc(
        GetHomeDashboard(repository),
        repository: repository,
        swapSuggestion: SwapHomeSuggestion(repository),
      )..add(const HomeDashboardRequested());
      addTearDown(bloc.close);
      final loaded = await bloc.stream.firstWhere((s) => s.dashboard != null);
      final before = loaded.dashboard!.suggestion!.recipeId;

      bloc.add(const HomeSuggestionSwapRequested());
      await bloc.stream.firstWhere((s) => s.isSwappingSuggestion);
      final swapped = await bloc.stream.firstWhere(
        (s) => !s.isSwappingSuggestion,
      );

      expect(swapped.dashboard!.suggestion!.recipeId, isNot(before));
      expect(swapped.suggestionSwapFailed, isFalse);
      // Everything else on the dashboard stays.
      expect(
        swapped.dashboard!.nutrition.goalCalories,
        loaded.dashboard!.nutrition.goalCalories,
      );
    });

    test('a failed swap keeps the suggestion and reports it', () async {
      final inner = InMemoryHomeRepository(
        recommendationsRepository: InMemoryRecommendationsRepository(
          store: SharedPreferencesKeyValueStore(),
        ),
      );
      final repository = _FailingSwapRepository(inner);
      final bloc = HomeBloc(
        GetHomeDashboard(repository),
        repository: repository,
        swapSuggestion: SwapHomeSuggestion(repository),
      )..add(const HomeDashboardRequested());
      addTearDown(bloc.close);
      final loaded = await bloc.stream.firstWhere((s) => s.dashboard != null);

      bloc.add(const HomeSuggestionSwapRequested());
      final failed = await bloc.stream.firstWhere(
        (s) => s.suggestionSwapFailed,
      );

      expect(failed.isSwappingSuggestion, isFalse);
      expect(
        failed.dashboard!.suggestion!.recipeId,
        loaded.dashboard!.suggestion!.recipeId,
      );
    });
  });

  group('Home screen', () {
    Future<void> launch(WidgetTester tester, Size size, double scale) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      AppRouter.router.go('/home');
      await tester.pumpWidget(const NutriVisionApp());
      await _flushUi(tester);
    }

    for (final (size, scale) in const [
      (Size(320, 568), 1.3),
      (Size(390, 844), 1.0),
      (Size(430, 932), 1.3),
    ]) {
      testWidgets('Swap replaces the AI suggestion '
          '(${size.width.toInt()}×${size.height.toInt()} @ $scale)', (
        tester,
      ) async {
        await launch(tester, size, scale);
        final bloc = tester.element(find.byType(HomeScreen)).read<HomeBloc>();
        final before = bloc.state.dashboard!.suggestion!;
        // The suggestion card is below the fold on small phones.
        final position = tester
            .state<ScrollableState>(
              find.descendant(
                of: find.byType(CustomScrollView),
                matching: find.byType(Scrollable),
              ),
            )
            .position;
        position.jumpTo(position.maxScrollExtent);
        await tester.pump();

        final swap = find.bySemanticsLabel(
          'Swap ${before.title} for another suggestion',
        );
        expect(swap, findsOneWidget);
        await tester.runAsync(
          () => Scrollable.ensureVisible(tester.element(swap), alignment: 1.0),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        // Figma: an icon-only lime circle left of "Add to diary", same row.
        expect(find.text('Swap'), findsNothing);
        final swapButton = find.byKey(const ValueKey('homeSuggestionSwap'));
        expect(
          find.descendant(
            of: swapButton,
            matching: find.byIcon(Icons.sync_rounded),
          ),
          findsOneWidget,
        );
        final swapRect = tester.getRect(swapButton);
        final addRect = tester.getRect(find.bySemanticsLabel('Add to diary'));
        expect(swapRect.width, closeTo(swapRect.height, 0.01));
        expect(swapRect.right, lessThan(addRect.left));
        expect(
          (swapRect.center.dy - addRect.center.dy).abs(),
          lessThan(swapRect.height / 2),
        );

        await tester.tap(swap);
        await _flushUi(tester);

        final after = bloc.state.dashboard!.suggestion!;
        expect(after.recipeId, isNot(before.recipeId));
        expect(find.text(after.title), findsWidgets);
        // "Add to diary" stays next to Swap.
        expect(find.bySemanticsLabel('Add to diary'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
