import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/features/splash/presentation/screens/splash_screen.dart';
import 'package:nutrivision_capstone_project/features/welcome/presentation/screens/welcome_screen.dart';
import 'package:nutrivision_capstone_project/main.dart';

void main() {
  testWidgets('shows the NutriVision splash screen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const NutriVisionApp());

    expect(find.byType(SplashScreen), findsOneWidget);

    // The logo fades in over 750 ms and is announced once visible.
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.bySemanticsLabel('NutriVision'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(find.text('Eat well. Feel good.'), findsOneWidget);
  });
}
