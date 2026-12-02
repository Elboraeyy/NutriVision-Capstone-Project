import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/app/router/app_router.dart';
import 'package:nutrivision_capstone_project/features/home/presentation/screens/home_screen.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/logged_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_food_item.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_nutrition.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/bloc/meals_bloc.dart';
import 'package:nutrivision_capstone_project/main.dart';

Future<void> _flushUi(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 40)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _launchHome(WidgetTester tester, {double textScale = 1}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  AppRouter.router.go('/home');
  await tester.pumpWidget(const NutriVisionApp());
  await _flushUi(tester);
}

void main() {
  testWidgets('renders the Figma dashboard sections and empty meal state', (
    tester,
  ) async {
    await _launchHome(tester);

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Today’s nutrition'), findsOneWidget);
    expect(find.text('kcal consumed'), findsOneWidget);
    // Photo scanning is not available, so Home offers no scan button.
    expect(find.text('Scan a meal'), findsNothing);
    expect(find.text('Log food manually'), findsOneWidget);
    expect(find.text('Water'), findsOneWidget);
    expect(find.text('+250 ml'), findsOneWidget);
    expect(find.text('Recently logged'), findsOneWidget);
    expect(find.text('No meals logged yet today'), findsOneWidget);
    for (final label in [
      'Home',
      'Meal Plan',
      'Discover',
      'Progress',
      'Profile',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('formats calories with thousands separators', (tester) async {
    await _launchHome(tester);

    final context = tester.element(find.byType(HomeScreen));
    context.read<MealsBloc>().add(
      MealSaveRequested(
        LoggedMeal(
          id: 'home-test-meal',
          // Not a recipe title, so it never matches the AI suggestion.
          name: 'Herbed lentil test bowl',
          category: 'Lunch',
          timeLabel: 'Today',
          servingLabel: '1 bowl',
          imageUrl: '',
          nutrition: MealNutrition.fromTotals(
            calories: 1240,
            proteinGrams: 85,
            carbsGrams: 135,
            fatGrams: 40,
          ),
          foods: const [MealFoodItem(name: 'Bowl', amount: '1')],
          loggedAt: DateTime.now(),
        ),
      ),
    );
    await _flushUi(tester);

    expect(find.text('1,240'), findsOneWidget);
    expect(find.text('Herbed lentil test bowl'), findsOneWidget);
    expect(find.text('Est. 1,240 kcal'), findsOneWidget);
    expect(find.text('No meals logged yet today'), findsNothing);
  });

  testWidgets('respects the system text size up to 1.3', (tester) async {
    await _launchHome(tester, textScale: 1.2);
    var scaler = MediaQuery.textScalerOf(
      tester.element(find.text('Recently logged')),
    );
    expect(scaler.scale(10), closeTo(12, .001));

    await _launchHome(tester, textScale: 2);
    scaler = MediaQuery.textScalerOf(
      tester.element(find.text('Recently logged')),
    );
    expect(scaler.scale(10), closeTo(13, .001));
  });

  testWidgets('exposes the active navigation tab to assistive technology', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _launchHome(tester);

    expect(
      tester.getSemantics(find.bySemanticsLabel('Home')),
      containsSemantics(label: 'Home', isButton: true, isSelected: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Progress')),
      containsSemantics(label: 'Progress', isButton: true, isSelected: false),
    );
    semantics.dispose();
  });

  testWidgets('quick add water updates the water card', (tester) async {
    await _launchHome(tester);

    expect(find.textContaining('0 / '), findsWidgets);
    await tester.tap(find.text('+250 ml'));
    await _flushUi(tester);

    expect(find.textContaining('250 / '), findsOneWidget);
  });
}
