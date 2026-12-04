import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/app/router/app_router.dart';
import 'package:nutrivision_capstone_project/core/utils/calendar_days.dart';
import 'package:nutrivision_capstone_project/core/widgets/app_floating_navigation_bar.dart';
import 'package:nutrivision_capstone_project/core/widgets/app_segmented_tabs.dart';
import 'package:nutrivision_capstone_project/features/home/presentation/screens/home_screen.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/screens/meal_plan_screen.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/food_diary_screen.dart';
import 'package:nutrivision_capstone_project/main.dart';

// Owner request, 2026-12-03: the Diary was hidden behind a small Home link and
// looked like the Meal Plan. The "Meals" tab now holds both, one tap apart:
// Plan (what you plan to eat) and Diary (everything you ate). Plan:
// agents/tests/features/food_diary.md.
void main() {
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 2; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
    }
  }

  Future<void> open(WidgetTester tester, String location) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    AppRouter.router.go(location);
    await tester.pumpWidget(const NutriVisionApp());
    await settle(tester);
  }

  Finder section(String label) => find.descendant(
    of: find.byType(AppSegmentedTabs),
    matching: find.text(label),
  );

  int selectedSection(WidgetTester tester) =>
      tester.widget<AppSegmentedTabs>(find.byType(AppSegmentedTabs)).selected;

  testWidgets('the tab is called Meals', (tester) async {
    await open(tester, '/meal-plan');

    expect(
      find.descendant(
        of: find.byType(AppFloatingNavigationBar),
        matching: find.text('Meals'),
      ),
      findsOneWidget,
    );
    expect(find.text('Meal Plan'), findsNothing);
  });

  testWidgets('Plan and Diary are one tap apart', (tester) async {
    await open(tester, '/meal-plan');
    expect(find.byType(MealPlanScreen), findsOneWidget);
    expect(selectedSection(tester), 0);
    expect(find.text('Generate plan'), findsOneWidget);

    await tester.tap(section('Diary'));
    await settle(tester);

    expect(find.byType(FoodDiaryScreen), findsOneWidget);
    expect(selectedSection(tester), 1);
    expect(
      tester
          .widget<AppFloatingNavigationBar>(
            find.byType(AppFloatingNavigationBar),
          )
          .selectedIndex,
      1,
    );
    expect(
      find.text(
        'Everything you ate: scans, added food, and ticked plan meals.',
      ),
      findsOneWidget,
    );

    await tester.tap(section('Plan'));
    await settle(tester);

    expect(find.byType(MealPlanScreen), findsOneWidget);
    expect(find.text('Generate plan'), findsOneWidget);
  });

  testWidgets('switching keeps the same day', (tester) async {
    await open(tester, '/meal-plan');
    await tester.tap(find.bySemanticsLabel('Next day'));
    await settle(tester);

    await tester.tap(section('Diary'));
    await settle(tester);

    final tomorrow = CalendarDays.add(DateTime.now(), 1);
    expect(find.text(DateFormat('EEEE, MMM d').format(tomorrow)), findsWidgets);
  });

  testWidgets('Home opens the Diary from its card and its link', (
    tester,
  ) async {
    await open(tester, '/home');
    expect(find.text('Today’s diary'), findsOneWidget);

    await tester.tap(find.text('From logged food'));
    await settle(tester);
    expect(find.byType(FoodDiaryScreen), findsOneWidget);

    AppRouter.router.go('/home');
    await settle(tester);
    final link = find.text('Diary');
    await tester.runAsync(
      () => Scrollable.ensureVisible(tester.element(link), alignment: .5),
    );
    await tester.pump();
    await tester.tap(link);
    await settle(tester);
    expect(find.byType(FoodDiaryScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
  });
}
