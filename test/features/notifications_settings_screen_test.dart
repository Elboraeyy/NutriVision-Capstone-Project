import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/profile/data/repositories/in_memory_profile_repository.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/entities/profile_settings.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/usecases/clear_user_data.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/usecases/export_user_data.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/usecases/get_profile_settings.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/usecases/save_profile_settings.dart';
import 'package:nutrivision_capstone_project/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:nutrivision_capstone_project/features/profile/presentation/screens/notifications_settings_screen.dart';

// Notifications Settings (route `profile-notifications`).
// Plan: agents/tests/features/notifications_settings.md.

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

class _ProfileRepository extends InMemoryProfileRepository {
  _ProfileRepository({super.store});

  bool failSave = false;

  @override
  Future<void> saveSettings(ProfileSettings settings) {
    if (failSave) throw Exception('disk full');
    return super.saveSettings(settings);
  }
}

class _Harness {
  _Harness(this.bloc, this.repository);

  final ProfileBloc bloc;
  final _ProfileRepository repository;
}

Future<_Harness> _open(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final repository = _ProfileRepository(store: InMemoryKeyValueStore());
  final bloc = ProfileBloc(
    getSettings: GetProfileSettings(repository),
    saveSettings: SaveProfileSettings(repository),
    exportUserData: ExportUserData(repository),
    clearUserData: ClearUserData(repository),
    repository: repository,
  );
  addTearDown(bloc.close);
  await tester.runAsync(() async {
    bloc.add(const ProfileStarted());
    await Future<void>.delayed(const Duration(milliseconds: 200));
  });

  final router = GoRouter(
    initialLocation: '/profile',
    routes: [
      GoRoute(
        path: '/profile',
        name: 'profile',
        builder: (_, _) => const Scaffold(body: Text('Profile screen')),
        routes: [
          GoRoute(
            path: 'notifications',
            name: 'profile-notifications',
            builder: (_, _) => const NotificationsSettingsScreen(
              saveTimeout: Duration(seconds: 2),
            ),
          ),
        ],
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
  router.pushNamed('profile-notifications');
  await _flushUi(tester);
  return _Harness(bloc, repository);
}

Finder _pill(String setting) =>
    find.bySemanticsLabel(RegExp('^${RegExp.escape(setting)}, '));

Future<void> _choose(WidgetTester tester, String setting, String option) async {
  await tester.runAsync(
    () => Scrollable.ensureVisible(
      tester.element(_pill(setting)),
      alignment: 0.5,
    ),
  );
  await tester.pump();
  await tester.tap(_pill(setting));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

Future<void> _tapSave(WidgetTester tester) async {
  final save = find.text('Save changes');
  await tester.runAsync(
    () => Scrollable.ensureVisible(tester.element(save), alignment: 0.5),
  );
  await tester.pump();
  await tester.tap(save);
  await _flushUi(tester);
  await _flushUi(tester);
}

void main() {
  testWidgets('shows the Figma sections with the default schedules', (
    tester,
  ) async {
    await _open(tester);

    expect(find.text('Profile & Settings'), findsOneWidget);
    expect(find.text('Notifications settings.'), findsOneWidget);
    expect(find.text('A routine that works for you.'), findsOneWidget);
    expect(find.text('Device permission'), findsOneWidget);
    expect(find.textContaining('Permission hasn’t been checked'), findsOne);
    expect(find.text('Push notifications'), findsOneWidget);
    expect(find.text('Meal logging reminders'), findsOneWidget);
    // Meal and water reminders are on by default (subtitle + pill).
    expect(find.text('Daily at 9:00 AM'), findsNWidgets(2));
    expect(find.text('Every 2 hours'), findsNWidgets(2));
    expect(find.text('Meal reminders'), findsOneWidget);
    expect(find.text('Water reminders'), findsNWidgets(2)); // title + row
    expect(find.text('Sound & quiet hours'), findsOneWidget);
    expect(find.text('Reminder sound'), findsOneWidget);
    expect(find.text('Quiet hours'), findsOneWidget);
    expect(find.text('Not set'), findsOneWidget);
    expect(find.text('Choose'), findsNWidgets(2)); // push + sound
    expect(find.textContaining('editable drafts, not active'), findsOne);
    expect(find.text('Save changes'), findsOneWidget);
    expect(find.text('Draft only · No changes yet'), findsOneWidget);
    // Pills name the setting they change.
    for (final setting in [
      'Push notifications',
      'Meal reminders',
      'Water reminders',
      'Reminder sound',
      'Quiet hours',
    ]) {
      expect(
        tester.getSemantics(_pill(setting)),
        containsSemantics(isButton: true),
        reason: setting,
      );
    }
  });

  testWidgets('choices update the draft and the cards', (tester) async {
    await _open(tester);

    await _choose(tester, 'Push notifications', 'Allow notifications');
    expect(find.text('Allowed'), findsOneWidget);
    await _choose(tester, 'Meal reminders', '3x daily · Meals');
    expect(find.text('3x daily · Meals'), findsNWidgets(2)); // subtitle + pill
    await _choose(tester, 'Water reminders', 'Every 2 hours');
    expect(find.text('Every 2 hours'), findsNWidgets(2));
    await _choose(tester, 'Reminder sound', 'Gentle bell');
    expect(find.text('Gentle bell'), findsOneWidget);
    await _choose(tester, 'Quiet hours', '10:00 PM - 7:00 AM');
    expect(find.text('10:00 PM - 7:00 AM'), findsOneWidget);

    expect(find.text('Draft only · Unsaved changes'), findsOneWidget);
  });

  testWidgets('turning reminders off shows "No saved schedule"', (
    tester,
  ) async {
    await _open(tester);

    await _choose(tester, 'Meal reminders', 'Turn off');
    await _choose(tester, 'Water reminders', 'Turn off');

    expect(find.text('No saved schedule'), findsNWidgets(2));
    expect(find.text('Choose'), findsNWidgets(4));
  });

  testWidgets('saving stores the draft, confirms and returns', (tester) async {
    final harness = await _open(tester);
    await _choose(tester, 'Meal reminders', 'Lunch & Dinner');

    await _tapSave(tester);

    expect(find.text('Profile screen'), findsOneWidget);
    expect(find.text('Notification preferences saved.'), findsOneWidget);
    final saved = await tester.runAsync(harness.repository.getSettings);
    expect(saved!.mealReminders, isTrue);
    expect(saved.mealScheduleLabel, 'Lunch & Dinner');
    await _settleToasts(tester);
  });

  testWidgets('a failed save keeps the draft and shows an error', (
    tester,
  ) async {
    final harness = await _open(tester);
    harness.repository.failSave = true;
    await _choose(tester, 'Reminder sound', 'Silent');

    await _tapSave(tester);

    expect(find.text('Notifications settings.'), findsOneWidget);
    expect(
      find.text('Couldn’t save your preferences. Try again.'),
      findsOneWidget,
    );
    expect(find.textContaining('disk full'), findsNothing);
    expect(find.text('Silent'), findsOneWidget);
    expect(find.text('Draft only · Unsaved changes'), findsOneWidget);
    await _settleToasts(tester);
  });

  testWidgets('back returns to Profile without saving', (tester) async {
    final harness = await _open(tester);
    await _choose(tester, 'Reminder sound', 'Silent');

    await tester.tap(find.text('Profile & Settings'));
    await _flushUi(tester);

    expect(find.text('Profile screen'), findsOneWidget);
    final saved = await tester.runAsync(harness.repository.getSettings);
    expect(saved!.reminderSound, isNull);
  });

  group('no overflow', () {
    for (final size in const [Size(320, 568), Size(390, 844), Size(430, 932)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${size.width.toInt()}×${size.height.toInt()} @ $scale', (
          tester,
        ) async {
          await _open(tester, size: size, textScale: scale);
          expect(tester.takeException(), isNull);
          await _choose(tester, 'Meal reminders', '3x daily · Meals');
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
}
