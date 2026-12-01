import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/core/theme/app_colors.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/auth/data/repositories/in_memory_auth_repository.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/usecases/sign_in.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/usecases/sign_out.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/usecases/sign_up.dart';
import 'package:nutrivision_capstone_project/features/auth/presentation/bloc/auth_session_bloc.dart';
import 'package:nutrivision_capstone_project/features/profile/presentation/screens/profile_screen.dart';

// Profile & Settings tab (route `profile`). Plan: agents/tests/features/profile.md.

const _rows = {
  'Goals & Dietary Preferences': (
    'Daily targets, allergies & food choices',
    'profile-preferences',
  ),
  'Notifications Settings': (
    'Meal logging & water reminders',
    'profile-notifications',
  ),
  'Privacy & Data Management': (
    'Your diary, data options & AI',
    'profile-privacy',
  ),
};

Future<void> _flushUi(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<AuthSessionBloc> _open(
  WidgetTester tester, {
  String? name = 'Maya',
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

  final repository = InMemoryAuthRepository();
  final auth = AuthSessionBloc(
    repository: repository,
    signIn: SignIn(repository),
    signUp: SignUp(repository),
    signOut: SignOut(repository),
  );
  addTearDown(auth.close);
  if (name != null) {
    await tester.runAsync(() async {
      auth.add(
        SignUpRequested(
          name: name,
          email: 'test.user@example.test',
          password: 'TestPass1',
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
  }

  Widget stub(String text) => Scaffold(body: Text(text));
  final router = GoRouter(
    initialLocation: '/profile',
    routes: [
      GoRoute(
        path: '/profile',
        name: 'profile',
        builder: (_, _) => const ProfileScreen(),
        routes: [
          for (final route in _rows.values)
            GoRoute(
              path: route.$2,
              name: route.$2,
              builder: (_, _) => stub('route:${route.$2}'),
            ),
        ],
      ),
      GoRoute(path: '/sign-in', builder: (_, _) => stub('Sign in screen')),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    BlocProvider.value(
      value: auth,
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
  await _flushUi(tester);
  return auth;
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.runAsync(
    () => Scrollable.ensureVisible(tester.element(finder), alignment: 0.5),
  );
  await tester.pump();
  await tester.tap(finder);
}

void main() {
  testWidgets('shows the Figma sections', (tester) async {
    await _open(tester);

    expect(find.text('NutriVision'), findsOneWidget);
    expect(find.text('Profile & settings.'), findsOneWidget);
    expect(find.text('Your nutrition, your way.'), findsOneWidget);
    expect(find.text('Maya'), findsOneWidget);
    expect(find.text('Your NutriVision profile'), findsOneWidget);
    expect(find.text('Account settings'), findsOneWidget);
    for (final entry in _rows.entries) {
      expect(find.text(entry.key), findsOneWidget);
      expect(find.text(entry.value.$1), findsOneWidget);
      expect(
        tester.getSemantics(
          find.bySemanticsLabel('${entry.key}. ${entry.value.$1}'),
        ),
        containsSemantics(isButton: true),
      );
    }
    expect(find.text('Sign out'), findsOneWidget);
    expect(find.text('Sign out of your account'), findsOneWidget);
  });

  testWidgets('sign out uses the error colour plus an icon and label', (
    tester,
  ) async {
    await _open(tester);

    final title = tester.widget<Text>(find.text('Sign out'));
    expect(title.style?.color, AppColors.errorRed);
    expect(find.byIcon(Icons.logout_rounded), findsOneWidget);
  });

  testWidgets('without a name the card says "Guest"', (tester) async {
    await _open(tester, name: null);

    expect(find.text('Guest'), findsOneWidget);
  });

  for (final entry in _rows.entries) {
    testWidgets('"${entry.key}" opens ${entry.value.$2}', (tester) async {
      await _open(tester);

      await _tapVisible(tester, find.text(entry.key));
      await _flushUi(tester);

      expect(find.text('route:${entry.value.$2}'), findsOneWidget);
    });
  }

  testWidgets('sign out asks first; Cancel keeps you signed in', (
    tester,
  ) async {
    final auth = await _open(tester);

    await _tapVisible(tester, find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out?'), findsNothing);
    expect(auth.state.status, AuthSessionStatus.signedIn);
    expect(find.text('Profile & settings.'), findsOneWidget);
  });

  testWidgets('confirming sign out signs out and opens Sign in', (
    tester,
  ) async {
    final auth = await _open(tester);

    await _tapVisible(tester, find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out').last);
    await _flushUi(tester);
    await _flushUi(tester);

    expect(auth.state.status, AuthSessionStatus.signedOut);
    expect(find.text('Sign in screen'), findsOneWidget);
    expect(find.text('You have been logged out.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 500));
  });

  group('no overflow', () {
    for (final size in const [Size(320, 568), Size(390, 844), Size(430, 932)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${size.width.toInt()}×${size.height.toInt()} @ $scale', (
          tester,
        ) async {
          await _open(
            tester,
            name: 'Maya Alexandra Hernández-Smith',
            size: size,
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
          await tester.runAsync(
            () => Scrollable.ensureVisible(
              tester.element(find.text('Sign out')),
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
