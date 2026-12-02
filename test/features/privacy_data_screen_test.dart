import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/profile/data/repositories/in_memory_profile_repository.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/usecases/clear_user_data.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/usecases/export_user_data.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/usecases/get_profile_settings.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/usecases/save_profile_settings.dart';
import 'package:nutrivision_capstone_project/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:nutrivision_capstone_project/features/profile/presentation/screens/privacy_data_screen.dart';

// Privacy & Data Management (route `profile-privacy`).
// Plan: agents/tests/features/privacy_data.md.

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

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.runAsync(
    () => Scrollable.ensureVisible(tester.element(finder), alignment: 0.5),
  );
  await tester.pump();
  await tester.tap(finder);
}

class _ProfileRepository extends InMemoryProfileRepository {
  _ProfileRepository({super.store});

  bool failExport = false;
  int clearCalls = 0;

  @override
  Future<Map<String, dynamic>> exportUserData() {
    if (failExport) throw Exception('export offline');
    return super.exportUserData();
  }

  @override
  Future<void> clearAllUserLogs() {
    clearCalls++;
    return super.clearAllUserLogs();
  }
}

Future<_ProfileRepository> _open(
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
            path: 'privacy',
            name: 'profile-privacy',
            builder: (_, _) => const PrivacyDataScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/diary',
        name: 'food-diary',
        builder: (_, _) => const Scaffold(body: Text('Food diary screen')),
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
  router.pushNamed('profile-privacy');
  await _flushUi(tester);
  return repository;
}

Finder _switchFor(String title) =>
    find.bySemanticsLabel(RegExp('^${RegExp.escape(title)}'));

Future<void> _openDeleteConfirm(WidgetTester tester) async {
  await _tapVisible(tester, find.text('Clear food & water logs'));
  await tester.pump();
}

OutlinedButton _deleteButton(WidgetTester tester) =>
    tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.text('Delete'),
        matching: find.byType(OutlinedButton),
      ),
    );

void main() {
  testWidgets('shows the Figma sections', (tester) async {
    await _open(tester);

    expect(find.text('Profile & Settings'), findsOneWidget);
    expect(find.text('Privacy & data management.'), findsOneWidget);
    expect(find.text('Understand your data and your options.'), findsOne);
    expect(find.text('View your data'), findsOneWidget);
    expect(find.text('Open food diary'), findsOneWidget);
    expect(find.text('View & review your logged food entries'), findsOne);
    expect(find.text('Privacy & AI data'), findsOneWidget);
    expect(find.text('Use goals & intake in AI assistant'), findsOneWidget);
    expect(find.text('Share anonymous usage diagnostics'), findsOneWidget);
    expect(find.text('How your data is used'), findsOneWidget);
    expect(find.text('Review AI estimates'), findsOneWidget);
    expect(find.text('Manage account data'), findsOneWidget);
    expect(find.text('Request data export'), findsOneWidget);
    expect(find.text('Clear food & water logs'), findsOneWidget);
    expect(find.text('Confirm log deletion'), findsNothing);
    expect(find.byType(Switch), findsNWidgets(2));
  });

  testWidgets('"Open food diary" opens the diary', (tester) async {
    await _open(tester);

    await tester.tap(find.text('Open food diary'));
    await _flushUi(tester);

    expect(find.text('Food diary screen'), findsOneWidget);
  });

  testWidgets('the switches save the privacy settings', (tester) async {
    final repository = await _open(tester);

    await _tapVisible(tester, _switchFor('Share anonymous usage diagnostics'));
    await _flushUi(tester);
    await _tapVisible(tester, _switchFor('Use goals & intake in AI assistant'));
    await _flushUi(tester);

    final saved = await tester.runAsync(repository.getSettings);
    expect(saved!.shareAnonymousAnalytics, isTrue);
    // Off by default, so tapping the switch turns it on.
    expect(saved.allowAiContext, isTrue);
  });

  testWidgets('a data export opens the export dialog', (tester) async {
    await _open(tester);

    await _tapVisible(tester, find.text('Request data export'));
    await _flushUi(tester);
    await tester.pumpAndSettle();

    expect(find.text('Your NutriVision export'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Your NutriVision export'), findsNothing);
  });

  testWidgets('a failed export shows an error without exception text', (
    tester,
  ) async {
    final repository = await _open(tester);
    repository.failExport = true;

    await _tapVisible(tester, find.text('Request data export'));
    await _flushUi(tester);

    expect(find.text('Couldn’t prepare your export. Try again.'), findsOne);
    expect(find.textContaining('export offline'), findsNothing);
    expect(find.text('Your NutriVision export'), findsNothing);
    await _settleToasts(tester);
  });

  testWidgets('Delete is enabled only after the acknowledgement', (
    tester,
  ) async {
    final repository = await _open(tester);

    await _openDeleteConfirm(tester);
    expect(find.text('Confirm log deletion'), findsOneWidget);
    expect(_deleteButton(tester).onPressed, isNull);

    await _tapVisible(
      tester,
      find.text('I understand this is permanent and irreversible'),
    );
    await tester.pump();
    expect(_deleteButton(tester).onPressed, isNotNull);

    await _tapVisible(tester, find.text('Delete'));
    await _flushUi(tester);

    expect(repository.clearCalls, 1);
    expect(find.text('Confirm log deletion'), findsNothing);
    expect(
      find.text('Cleared your logged meals and water history.'),
      findsOneWidget,
    );
    await _settleToasts(tester);
  });

  testWidgets('Cancel closes the confirmation without clearing', (
    tester,
  ) async {
    final repository = await _open(tester);

    await _openDeleteConfirm(tester);
    await _tapVisible(tester, find.text('Cancel'));
    await tester.pump();

    expect(find.text('Confirm log deletion'), findsNothing);
    expect(repository.clearCalls, 0);
  });

  testWidgets('back returns to Profile', (tester) async {
    await _open(tester);

    await tester.tap(find.text('Profile & Settings'));
    await _flushUi(tester);

    expect(find.text('Profile screen'), findsOneWidget);
  });

  group('no overflow', () {
    for (final size in const [Size(320, 568), Size(390, 844), Size(430, 932)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${size.width.toInt()}×${size.height.toInt()} @ $scale', (
          tester,
        ) async {
          await _open(tester, size: size, textScale: scale);
          expect(tester.takeException(), isNull);
          await _openDeleteConfirm(tester);
          await tester.runAsync(
            () => Scrollable.ensureVisible(
              tester.element(find.text('Delete')),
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
