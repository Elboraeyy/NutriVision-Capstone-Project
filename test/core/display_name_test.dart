import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/app/router/app_router.dart';
import 'package:nutrivision_capstone_project/core/utils/display_name.dart';
import 'package:nutrivision_capstone_project/features/auth/data/repositories/in_memory_auth_repository.dart';
import 'package:nutrivision_capstone_project/main.dart';

// Owner request, 2026-12-03: a name typed in lower case shows with capitals
// ("ahmed" → "Ahmed"); the stored name is unchanged. Plan:
// agents/tests/features/shared-ui.md.
void main() {
  test('each word starts with a capital letter', () {
    expect(displayName('ahmed'), 'Ahmed');
    expect(displayName('  ahmed khaled '), 'Ahmed Khaled');
    expect(displayName('mARY'), 'MARY');
    expect(displayName('nour el-din'), 'Nour El-din');
    expect(displayName(''), '');
  });

  testWidgets('Home and Profile show the capitalized name', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = InMemoryAuthRepository();
    await tester.runAsync(
      () => auth.signUp(
        name: 'ahmed',
        email: 'ahmed@example.com',
        password: 'Password1',
      ),
    );
    AppRouter.router.go('/home');
    await tester.pumpWidget(NutriVisionApp(authRepository: auth));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(find.textContaining('Ahmed.', findRichText: true), findsOneWidget);
    expect(find.textContaining('ahmed.', findRichText: true), findsNothing);

    AppRouter.router.go('/profile');
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump(const Duration(milliseconds: 600));
    }
    expect(find.text('Ahmed'), findsOneWidget);
  });

  // Owner request, 2026-12-04: Home greets with the first name only.
  test('firstName keeps only the first word, capitalized', () {
    expect(firstName('ahmed khalil'), 'Ahmed');
    expect(firstName('  Maya  '), 'Maya');
    expect(firstName(''), '');
  });
}
