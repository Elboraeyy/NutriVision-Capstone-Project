import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/app/router/app_router.dart';
import 'package:nutrivision_capstone_project/core/theme/app_progress_colors.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/presentation/screens/ai_conversation_screen.dart';
import 'package:nutrivision_capstone_project/features/home/presentation/screens/home_screen.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/logged_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_food_item.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_nutrition.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/bloc/meals_bloc.dart';
import 'package:nutrivision_capstone_project/features/water_tracker/presentation/bloc/water_bloc.dart';
import 'package:nutrivision_capstone_project/main.dart';

Future<void> _flushUi(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 40)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _launchHome(
  WidgetTester tester, {
  double textScale = 1,
  double height = 844,
  double width = 390,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = Size(width, height);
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
    expect(find.text('Scan a meal'), findsOneWidget);
    expect(find.text('Log food manually'), findsOneWidget);
    expect(find.text('Water'), findsOneWidget);
    expect(find.text('+250 ml'), findsOneWidget);
    expect(find.text('Today’s diary'), findsOneWidget);
    expect(find.text('No meals logged yet today'), findsOneWidget);
    for (final label in ['Home', 'Meals', 'Discover', 'Progress', 'Profile']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('each macro says how much is left', (tester) async {
    await _launchHome(tester);

    expect(find.textContaining(RegExp(r'^[\d,]+ g left$')), findsNWidgets(3));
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

  // Owner request, 2026-12-03: the number in the ring follows the ring's
  // colour, in a darker shade that stays readable.
  testWidgets('the calories number follows the ring colour', (tester) async {
    await _launchHome(tester);
    Color? numberColor(String text) =>
        tester.widget<Text>(find.text(text)).style?.color;
    expect(numberColor('0'), AppProgressColors.textOf(0, 2000));

    final context = tester.element(find.byType(HomeScreen));
    context.read<MealsBloc>().add(
      MealSaveRequested(
        LoggedMeal(
          id: 'home-ring-meal',
          name: 'Herbed lentil test bowl',
          category: 'Lunch',
          timeLabel: 'Today',
          servingLabel: '1 bowl',
          imageUrl: '',
          nutrition: MealNutrition.fromTotals(
            calories: 2400,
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

    expect(numberColor('2,400'), AppProgressColors.overText);
  });

  testWidgets('respects the system text size up to 1.3', (tester) async {
    await _launchHome(tester, textScale: 1.2);
    var scaler = MediaQuery.textScalerOf(
      tester.element(find.text('Today’s diary')),
    );
    expect(scaler.scale(10), closeTo(12, .001));

    await _launchHome(tester, textScale: 2);
    scaler = MediaQuery.textScalerOf(
      tester.element(find.text('Today’s diary')),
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

  testWidgets('the water card turns red over the goal', (tester) async {
    await _launchHome(tester);
    tester
        .element(find.byType(HomeScreen))
        .read<WaterBloc>()
        .add(const WaterAdded(9000));
    await _flushUi(tester);

    final label = find.textContaining(RegExp(r'^9,000 / [\d,]+ ml$'));
    expect(tester.widget<Text>(label).style?.color, AppProgressColors.overText);
  });

  group('Get started card', () {
    testWidgets('a new user sees three first steps', (tester) async {
      await _launchHome(tester, height: 1800);

      expect(find.text('New here? Start with these'), findsOneWidget);
      expect(find.text('Log your first meal'), findsOneWidget);
      expect(find.text('Plan your meals'), findsOneWidget);
      expect(find.text('Ask the AI assistant'), findsOneWidget);
    });

    testWidgets('it disappears once a meal is logged', (tester) async {
      await _launchHome(tester, height: 1800);
      final context = tester.element(find.byType(HomeScreen));
      context.read<MealsBloc>().add(
        MealSaveRequested(
          LoggedMeal(
            id: 'first-meal',
            name: 'Herbed lentil test bowl',
            category: 'Lunch',
            timeLabel: 'Today',
            servingLabel: '1 bowl',
            imageUrl: '',
            nutrition: MealNutrition.fromTotals(
              calories: 500,
              proteinGrams: 30,
              carbsGrams: 50,
              fatGrams: 15,
            ),
            foods: const [MealFoodItem(name: 'Bowl', amount: '1')],
            loggedAt: DateTime.now(),
          ),
        ),
      );
      await _flushUi(tester);

      expect(find.text('New here? Start with these'), findsNothing);
    });

    testWidgets('the AI step opens the assistant', (tester) async {
      await _launchHome(tester, height: 1800);

      final step = find.text('Ask the AI assistant');
      await tester.runAsync(
        () => Scrollable.ensureVisible(tester.element(step), alignment: .5),
      );
      await tester.pump();
      await tester.tap(step);
      await _flushUi(tester);

      expect(find.byType(AiConversationScreen), findsOneWidget);
    });
  });

  // Owner request, 2026-12-04: the nutrition card moves up with the page
  // and, once it reaches the top of the screen, shrinks with an animation
  // into a compact card that stays there.
  group('pinned nutrition summary', () {
    final fullCard = find.text('From logged food');
    final pinnedCard = find.byKey(const ValueKey('pinned-card'));
    Finder compactCard() =>
        find.bySemanticsLabel(RegExp(r'^Today’s nutrition: '));

    // Drags the content below the floating card, as a finger would.
    Future<void> scrollBy(WidgetTester tester, double dy) async {
      final view = tester.view.physicalSize;
      await tester.dragFrom(
        Offset(view.width / 2, view.height * .72),
        Offset(0, dy),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
    }

    double offset(WidgetTester tester) => tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .pixels;

    // Owner request, 2026-12-04 (later): the green header goes back to
    // scrolling up with the page; only the status bar stays green.
    testWidgets('the green header moves up with the page', (tester) async {
      await _launchHome(tester);
      final header = find.text('NutriVision');
      final before = tester.getRect(header).top;

      await scrollBy(tester, -60);

      expect(offset(tester), greaterThan(20));
      expect(before - tester.getRect(header).top, closeTo(offset(tester), 1));
      // Its text does not fade.
      final fades = tester.widgetList<Opacity>(
        find.ancestor(of: header, matching: find.byType(Opacity)),
      );
      expect(fades.every((o) => o.opacity == 1), isTrue);
    });

    testWidgets('a short scroll moves the full card up with the page', (
      tester,
    ) async {
      await _launchHome(tester);
      final before = tester.getRect(fullCard).top;

      await scrollBy(tester, -70);

      expect(pinnedCard, findsNothing);
      expect(compactCard(), findsNothing);
      final moved = before - tester.getRect(fullCard).top;
      expect(moved, closeTo(offset(tester), 1));
      expect(moved, greaterThan(30));
    });

    testWidgets('at the top of the screen the card shrinks into the compact '
        'card', (tester) async {
      await _launchHome(tester);
      final fullHeight = tester.getRect(fullCard).height;
      expect(fullHeight, greaterThan(0));

      final view = tester.view.physicalSize;
      await tester.dragFrom(
        Offset(view.width / 2, view.height * .72),
        const Offset(0, -300),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      // Mid-animation: between the full and the compact height.
      final mid = tester.getRect(pinnedCard).height;
      expect(mid, lessThan(244));
      expect(mid, greaterThan(70));

      await tester.pump(const Duration(seconds: 1));
      final pinned = tester.getRect(pinnedCard);
      expect(pinned.height, closeTo(70, .5));
      expect(pinned.top, closeTo(8, .5));
      expect(compactCard(), findsOneWidget);
      expect(find.text('0 kcal'), findsOneWidget);
      expect(find.textContaining(RegExp(r'^[\d,]+ remaining$')), findsOne);

      await scrollBy(tester, 800);
      expect(offset(tester), closeTo(0, .5));
      expect(pinnedCard, findsNothing);
      expect(compactCard(), findsNothing);
      expect(fullCard, findsOneWidget);
    });

    testWidgets('tapping the compact card goes back to the top', (
      tester,
    ) async {
      await _launchHome(tester);
      await scrollBy(tester, -400);

      await tester.tap(compactCard());
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(offset(tester), closeTo(0, .5));
      expect(fullCard, findsOneWidget);
    });

    for (final size in const [Size(320, 568), Size(390, 844), Size(430, 932)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('compact card has no overflow at '
            '${size.width.toInt()}×${size.height.toInt()} @ $scale', (
          tester,
        ) async {
          await _launchHome(
            tester,
            textScale: scale,
            width: size.width,
            height: size.height,
          );
          await scrollBy(tester, -400);

          expect(compactCard(), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
