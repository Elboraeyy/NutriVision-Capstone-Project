import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/nutrition/data/repositories/ai_food_estimate_repository.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/usecases/estimate_food_nutrition.dart';
import 'package:nutrivision_capstone_project/features/nutrition/presentation/cubit/food_check_cubit.dart';
import 'package:nutrivision_capstone_project/features/onboarding/data/repositories/in_memory_onboarding_repository.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/entities/onboarding_profile.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/usecases/complete_onboarding.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/usecases/save_onboarding_draft.dart';
import 'package:nutrivision_capstone_project/features/onboarding/presentation/bloc/onboarding_bloc.dart';
import 'package:nutrivision_capstone_project/features/profile/presentation/screens/goals_preferences_screen.dart';

import 'fakes/food_estimate_fakes.dart';

// Goals & Dietary Preferences (route `profile-preferences`).
// Plan: agents/tests/features/goals_preferences.md.

const _profile = OnboardingProfile(
  goal: 'Eat healthier',
  dietaryPreferences: {'Flexitarian'},
  allergies: {'Peanuts'},
  excludedIngredients: {'Alcohol'},
  favoriteFoods: {'Oats', 'Berries', 'Salmon'},
  isCompleted: true,
);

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

Future<OnboardingBloc> _open(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1.0,
  FakeFoodEstimateRemote? foodRemote,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final repository = InMemoryOnboardingRepository();
  final bloc = OnboardingBloc(
    initialProfile: _profile,
    saveDraft: SaveOnboardingDraft(repository),
    complete: CompleteOnboarding(repository),
  );
  addTearDown(bloc.close);

  final router = GoRouter(
    initialLocation: '/profile',
    routes: [
      GoRoute(
        path: '/profile',
        name: 'profile',
        builder: (_, _) => const Scaffold(body: Text('Profile screen')),
        routes: [
          GoRoute(
            path: 'preferences',
            name: 'profile-preferences',
            builder: (_, _) => const GoalsPreferencesScreen(),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  final foodCheck = foodRemote == null
      ? null
      : FoodCheckCubit(
          estimateFoodNutrition: EstimateFoodNutrition(
            AiFoodEstimateRepository(remote: foodRemote),
          ),
        );
  if (foodCheck != null) addTearDown(foodCheck.close);
  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider.value(value: bloc),
        if (foodCheck != null) BlocProvider.value(value: foodCheck),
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
  router.pushNamed('profile-preferences');
  await _flushUi(tester);
  return bloc;
}

String _n(int value) => NumberFormat.decimalPattern().format(value);

Finder _target(String label) =>
    find.bySemanticsLabel(RegExp('^${RegExp.escape(label)} target, '));

Future<void> _editTarget(
  WidgetTester tester,
  String label,
  String value,
) async {
  await _tapVisible(tester, _target(label));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).last, value);
  await tester.tap(find.text('Apply'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the Figma sections from the saved profile', (
    tester,
  ) async {
    await _open(tester);
    final targets = _profile.effectiveTargets;

    expect(find.text('Profile & Settings'), findsOneWidget);
    expect(find.text('Goals & dietary preferences.'), findsOneWidget);
    expect(find.text('Shape your targets and food choices.'), findsOneWidget);
    expect(find.text('Your goal'), findsOneWidget);
    expect(find.text('Eat healthier'), findsOneWidget);
    expect(find.text('Your primary nutrition goal'), findsOneWidget);
    expect(find.text('Allergies'), findsOneWidget);
    expect(find.text('Peanuts'), findsOneWidget);
    expect(find.textContaining('cross-contact risk'), findsOneWidget);
    expect(find.text('Edit allergies'), findsOneWidget);
    expect(find.text('Your daily targets'), findsOneWidget);
    for (final (label, value, unit) in [
      ('Calories', targets.calories, 'kcal'),
      ('Protein', targets.proteinGrams, 'g'),
      ('Carbohydrates', targets.carbsGrams, 'g'),
      ('Fat', targets.fatGrams, 'g'),
      ('Water', targets.waterMl, 'ml'),
    ]) {
      expect(
        find.bySemanticsLabel('$label target, ${_n(value)} $unit. Edit'),
        findsOneWidget,
        reason: label,
      );
    }
    expect(find.text('Reset auto'), findsNothing);
    expect(find.text('Dietary pattern'), findsOneWidget);
    expect(find.text('Flexitarian'), findsOneWidget);
    expect(find.text('Food preferences'), findsOneWidget);
    expect(find.text('Alcohol'), findsOneWidget);
    for (final food in ['Oats', 'Berries', 'Salmon']) {
      expect(find.text(food), findsOneWidget);
    }
    expect(find.byTooltip('Edit excluded ingredients'), findsOneWidget);
    expect(find.byTooltip('Edit foods you like'), findsOneWidget);
    expect(find.text('Save changes'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(
      find.text('Current saved settings · Save only after editing'),
      findsOneWidget,
    );
  });

  testWidgets('editing a target marks it custom and unsaved', (tester) async {
    await _open(tester);

    await _editTarget(tester, 'Protein', '150');

    expect(find.bySemanticsLabel('Protein target, 150 g. Edit'), findsOne);
    expect(find.text('Reset auto'), findsOneWidget);
    expect(
      find.text('Unsaved edits · Save to update Home & plans'),
      findsOneWidget,
    );
  });

  testWidgets('an out-of-range target is rejected with a message', (
    tester,
  ) async {
    await _open(tester);

    await _editTarget(tester, 'Calories', '50');

    expect(find.text('Enter between 800 and 6000 kcal.'), findsOneWidget);
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
  });

  testWidgets('the dietary pattern menu changes the pattern', (tester) async {
    await _open(tester);

    await _tapVisible(
      tester,
      find.bySemanticsLabel(RegExp(r'^Dietary pattern, ')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vegetarian').last);
    await tester.pumpAndSettle();

    expect(find.text('Vegetarian'), findsOneWidget);
    expect(
      find.text('Unsaved edits · Save to update Home & plans'),
      findsOneWidget,
    );
  });

  testWidgets('Cancel reverts edits first, then goes back', (tester) async {
    await _open(tester);
    await _editTarget(tester, 'Fat', '70');

    await _tapVisible(tester, find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Reset auto'), findsNothing);
    expect(
      find.text('Current saved settings · Save only after editing'),
      findsOneWidget,
    );

    await _tapVisible(tester, find.text('Cancel'));
    await _flushUi(tester);
    expect(find.text('Profile screen'), findsOneWidget);
  });

  testWidgets('saving updates the profile, confirms and returns', (
    tester,
  ) async {
    final bloc = await _open(tester);
    await _editTarget(tester, 'Water', '2500');

    await _tapVisible(tester, find.text('Save changes'));
    await _flushUi(tester);

    expect(bloc.state.profile.customTargets?.waterMl, 2500);
    expect(find.text('Profile screen'), findsOneWidget);
    expect(find.text('Goals & preferences updated.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 500));
  });

  group('no overflow', () {
    for (final size in const [Size(320, 568), Size(390, 844), Size(430, 932)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${size.width.toInt()}×${size.height.toInt()} @ $scale', (
          tester,
        ) async {
          await _open(tester, size: size, textScale: scale);
          expect(tester.takeException(), isNull);
          await tester.runAsync(
            () => Scrollable.ensureVisible(
              tester.element(find.text('Save changes')),
              alignment: 0.5,
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group('custom entries checked with AI', () {
    Future<void> addCustom(
      WidgetTester tester,
      String hint,
      String name,
    ) async {
      await tester.enterText(find.widgetWithText(TextField, hint), name);
      await tester.tap(find.byTooltip('Add'));
      await _flushUi(tester);
    }

    testWidgets('a liked food is added with the corrected name', (
      tester,
    ) async {
      final remote = FakeFoodEstimateRemote({'koshary': koshariJson});
      await _open(tester, foodRemote: remote);

      await _tapVisible(tester, find.byTooltip('Edit foods you like'));
      await tester.pumpAndSettle();
      await addCustom(tester, 'Add a food you like', 'koshary');

      expect(remote.asked, ['koshary']);
      expect(find.widgetWithText(FilterChip, 'Koshari'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'koshary'), findsNothing);
    });

    testWidgets('a liked "food" that is not a food is refused in place', (
      tester,
    ) async {
      await _open(
        tester,
        foodRemote: FakeFoodEstimateRemote({'my table': null}),
      );

      await _tapVisible(tester, find.byTooltip('Edit foods you like'));
      await tester.pumpAndSettle();
      await addCustom(tester, 'Add a food you like', 'my table');

      expect(find.textContaining('doesn’t look like a food'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'my table'), findsNothing);
    });

    testWidgets('a custom allergy is never sent to the AI', (tester) async {
      final remote = FakeFoodEstimateRemote(const {});
      await _open(tester, foodRemote: remote);

      await _tapVisible(tester, find.text('Edit allergies'));
      await tester.pumpAndSettle();
      await addCustom(tester, 'Add allergy (e.g. Mustard)', 'Mustard');

      expect(remote.asked, isEmpty);
      expect(find.widgetWithText(FilterChip, 'Mustard'), findsOneWidget);
    });
  });
}
