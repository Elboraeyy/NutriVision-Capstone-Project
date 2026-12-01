import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/auth/data/repositories/in_memory_auth_repository.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/usecases/mark_welcome_seen.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/usecases/restore_session.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/usecases/sign_in.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/usecases/sign_out.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/usecases/sign_up.dart';
import 'package:nutrivision_capstone_project/features/auth/presentation/bloc/auth_session_bloc.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_food_item.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/delete_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/get_recent_meals.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/save_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/bloc/meals_bloc.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/meal_screen.dart';
import 'package:nutrivision_capstone_project/features/nutrition/data/repositories/in_memory_nutrition_repository.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/entities/food_nutrition_item.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/usecases/find_best_food_match.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/usecases/get_favorite_foods.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/usecases/search_foods.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/usecases/toggle_favorite_food.dart';
import 'package:nutrivision_capstone_project/features/nutrition/presentation/bloc/food_catalog_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The two remaining deferred architecture violations, repaired with the
/// owner's approval (agents/skills/architecture-audit-refactor.md): blocs and
/// screens reach repositories through use cases and blocs only.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('AuthSessionBloc uses its use cases', () {
    test('restoring the session runs the RestoreSession use case', () async {
      final auth = InMemoryAuthRepository();
      final restore = _CountingRestoreSession(auth);
      final bloc = AuthSessionBloc(
        repository: auth,
        signIn: SignIn(auth),
        signUp: SignUp(auth),
        signOut: SignOut(auth),
        restoreSession: restore,
      );
      addTearDown(bloc.close);

      bloc.add(const AuthSessionRestoreRequested());
      await bloc.stream
          .firstWhere((s) => s.status != AuthSessionStatus.loading)
          .timeout(const Duration(seconds: 5));

      expect(restore.calls, 1);
      expect(bloc.state.status, AuthSessionStatus.signedOut);
    });

    test('marking the welcome screen seen runs MarkWelcomeSeen', () async {
      final auth = InMemoryAuthRepository();
      final mark = _CountingMarkWelcomeSeen(auth);
      final bloc = AuthSessionBloc(
        repository: auth,
        signIn: SignIn(auth),
        signUp: SignUp(auth),
        signOut: SignOut(auth),
        markWelcomeSeen: mark,
      );
      addTearDown(bloc.close);

      bloc.add(const WelcomeSeenMarked());
      await _settle();

      expect(mark.calls, 1);
      expect(bloc.state.hasSeenWelcome, isTrue);
    });
  });

  group('MealsBloc matches foods through the FindBestFoodMatch use case', () {
    MealsBloc blocWith(FindBestFoodMatch? match) {
      final repository = InMemoryMealsRepository(seedDefaultIfEmpty: false);
      final bloc = MealsBloc(
        getRecentMeals: GetRecentMeals(repository),
        saveMeal: SaveMeal(repository),
        deleteMeal: DeleteMeal(repository),
        mealsRepository: repository,
        findBestFoodMatch: match,
      );
      addTearDown(bloc.close);
      return bloc;
    }

    Future<MealsBloc> renamed(FindBestFoodMatch? match) async {
      final bloc = blocWith(match);
      bloc
        ..add(MealManualDraftStarted(category: 'Lunch', loggedAt: DateTime(1)))
        ..add(
          const MealDraftFoodAdded(
            MealFoodItem(
              name: 'Mystery dish',
              amount: '100',
              caloriesPer100g: 10,
              proteinPer100g: 1,
              carbsPer100g: 1,
              fatPer100g: 1,
            ),
          ),
        );
      await _settle();
      bloc.add(const MealDraftFoodUpdated(index: 0, name: 'Grilled chicken'));
      await _settle();
      return bloc;
    }

    test('a renamed food takes the matched reference nutrition', () async {
      final match = _CountingFindBestFoodMatch();
      final bloc = await renamed(match);

      expect(match.names, contains('Grilled chicken'));
      expect(bloc.state.draft?.foods.first.name, 'Grilled chicken');
      expect(bloc.state.draft?.foods.first.caloriesPer100g, 165);
    });

    test('without the use case the nutrition is left as entered', () async {
      final bloc = await renamed(null);

      expect(bloc.state.draft?.foods.first.name, 'Grilled chicken');
      expect(bloc.state.draft?.foods.first.caloriesPer100g, 10);
    });
  });

  testWidgets('the meal screen food picker lists foods from FoodCatalogBloc', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final nutrition = InMemoryNutritionRepository();
    final catalog = FoodCatalogBloc(
      searchFoods: SearchFoods(nutrition),
      getFavoriteFoods: GetFavoriteFoods(nutrition),
      toggleFavoriteFood: ToggleFavoriteFood(nutrition),
    );
    addTearDown(catalog.close);
    final repository = InMemoryMealsRepository(seedDefaultIfEmpty: false);
    final meals = MealsBloc(
      getRecentMeals: GetRecentMeals(repository),
      saveMeal: SaveMeal(repository),
      deleteMeal: DeleteMeal(repository),
      mealsRepository: repository,
    )..add(const MealsStarted());
    addTearDown(meals.close);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: meals),
          BlocProvider.value(value: catalog),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const MealScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final add = find.text('Add a food');
    await tester.ensureVisible(add);
    await tester.pump();
    await tester.tap(add);
    await tester.pumpAndSettle();

    expect(find.text('Add food item'), findsOneWidget);
    expect(find.text('Salmon fillet'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'tofu');
    await tester.pumpAndSettle();
    expect(find.text('Firm tofu'), findsOneWidget);
    expect(find.text('Salmon fillet'), findsNothing);
  });
}

Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class _CountingRestoreSession extends RestoreSession {
  _CountingRestoreSession(InMemoryAuthRepository super.auth);

  int calls = 0;

  @override
  Future<void> call() {
    calls++;
    return super.call();
  }
}

class _CountingMarkWelcomeSeen extends MarkWelcomeSeen {
  _CountingMarkWelcomeSeen(InMemoryAuthRepository super.auth);

  int calls = 0;

  @override
  Future<void> call() {
    calls++;
    return super.call();
  }
}

class _CountingFindBestFoodMatch extends FindBestFoodMatch {
  _CountingFindBestFoodMatch() : super(InMemoryNutritionRepository());

  final List<String> names = [];

  @override
  Future<FoodNutritionItem?> call(String name) {
    names.add(name);
    return super.call(name);
  }
}
