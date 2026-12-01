import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/logged_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_nutrition.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/delete_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/get_recent_meals.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/save_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/bloc/meals_bloc.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/widgets/meal_saved_sheet.dart';

// Popup Confirmation ("Meal saved to diary" sheet). Plan:
// agents/tests/features/meal_saved_sheet.md.

LoggedMeal _meal(
  String id, {
  required int kcal,
  required int protein,
  required int carbs,
  required int fat,
  int hour = 18,
  bool isEaten = true,
}) {
  final now = DateTime.now();
  return LoggedMeal(
    id: id,
    name: id == 'saved' ? 'Chicken & quinoa bowl' : 'Meal $id',
    category: 'Dinner',
    timeLabel: '6:30 PM',
    servingLabel: '1 bowl',
    imageUrl: '',
    nutrition: MealNutrition.fromTotals(
      calories: kcal,
      proteinGrams: protein,
      carbsGrams: carbs,
      fatGrams: fat,
    ),
    foods: const [],
    isEaten: isEaten,
    loggedAt: DateTime(now.year, now.month, now.day, hour, 30),
  );
}

final _saved = _meal('saved', kcal: 520, protein: 40, carbs: 54, fat: 16);

/// Opens the sheet over a router with Diary and Home stubs. Today's meals are
/// [meals]; the default goal is 2,000 kcal (no onboarding bloc).
Future<void> _openSheet(
  WidgetTester tester, {
  required List<LoggedMeal> meals,
  Size size = const Size(390, 844),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  final repository = InMemoryMealsRepository(
    initialMeals: meals,
    seedDefaultIfEmpty: false,
  );
  final bloc = MealsBloc(
    getRecentMeals: GetRecentMeals(repository),
    saveMeal: SaveMeal(repository),
    deleteMeal: DeleteMeal(repository),
    mealsRepository: repository,
  );
  addTearDown(bloc.close);
  await tester.runAsync(() async {
    bloc.add(const MealsStarted());
    await Future<void>.delayed(const Duration(milliseconds: 60));
  });
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, _) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () =>
                  showMealSavedConfirmation(context, savedMeal: _saved),
              child: const Text('open'),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/home',
        name: 'home',
        builder: (_, _) => const Text('home-route'),
      ),
      GoRoute(
        path: '/meals/diary',
        name: 'food-diary',
        builder: (_, _) => const Text('diary-route'),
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
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

final _todayMeals = [
  _saved,
  _meal('breakfast', kcal: 1240, protein: 85, carbs: 135, fat: 40, hour: 9),
];

void main() {
  testWidgets('shows the saved meal and today’s updated totals', (
    tester,
  ) async {
    await _openSheet(tester, meals: _todayMeals);

    expect(find.text('Meal saved to diary'), findsOneWidget);
    expect(find.textContaining('Dinner · 6:30 PM'), findsOneWidget);
    expect(find.text('Chicken & quinoa bowl'), findsOneWidget);
    expect(find.textContaining('520 kcal'), findsOneWidget);
    expect(find.text("Today's diary updated"), findsOneWidget);
    expect(find.text('240 kcal remaining'), findsOneWidget);
    expect(find.textContaining('1,760'), findsOneWidget);
    expect(find.text('125P'), findsOneWidget);
    expect(find.text('189C'), findsOneWidget);
    expect(find.text('56F'), findsOneWidget);
    expect(
      find.text('Diary, Home nutrition & Progress updated — no retry needed'),
      findsOneWidget,
    );
    expect(find.text('View in diary'), findsOneWidget);
    expect(find.text('Return Home'), findsOneWidget);
    expect(
      find.text('You can edit this meal anytime in your diary.'),
      findsOneWidget,
    );
  });

  testWidgets('planned meals are not counted in today’s totals', (
    tester,
  ) async {
    await _openSheet(
      tester,
      meals: [
        ..._todayMeals,
        _meal(
          'planned',
          kcal: 300,
          protein: 10,
          carbs: 20,
          fat: 5,
          isEaten: false,
        ),
      ],
    );

    expect(find.textContaining('1,760'), findsOneWidget);
    expect(find.text('240 kcal remaining'), findsOneWidget);
  });

  testWidgets('totals and the title are exposed to screen readers', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _openSheet(tester, meals: _todayMeals);

    expect(
      tester.getSemantics(find.text('Meal saved to diary')),
      matchesSemantics(
        label: 'Meal saved to diary',
        isHeader: true,
        isLiveRegion: true,
      ),
    );
    expect(
      find.bySemanticsLabel(
        RegExp(r'^Today’s diary updated\. 1,760 kilocalories eaten, 240'),
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('View in diary closes the sheet and opens the diary', (
    tester,
  ) async {
    await _openSheet(tester, meals: _todayMeals);

    await tester.tap(find.text('View in diary'));
    await tester.pumpAndSettle();

    expect(find.text('Meal saved to diary'), findsNothing);
    expect(find.text('diary-route'), findsOneWidget);
  });

  testWidgets('Return Home closes the sheet and opens Home', (tester) async {
    await _openSheet(tester, meals: _todayMeals);

    await tester.tap(find.text('Return Home'));
    await tester.pumpAndSettle();

    expect(find.text('Meal saved to diary'), findsNothing);
    expect(find.text('home-route'), findsOneWidget);
  });

  testWidgets('fits a small phone with large text by scrolling', (
    tester,
  ) async {
    await _openSheet(
      tester,
      meals: _todayMeals,
      size: const Size(320, 568),
      textScale: 1.3,
    );

    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Return Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Return Home'));
    await tester.pumpAndSettle();

    expect(find.text('home-route'), findsOneWidget);
  });
}
