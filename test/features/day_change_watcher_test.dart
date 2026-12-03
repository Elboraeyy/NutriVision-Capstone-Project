import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/app/day_change_watcher.dart';
import 'package:nutrivision_capstone_project/main.dart';

// Home and water showed yesterday's totals when the app stayed open past
// midnight or came back the next day (audit, 2026-12-03). Plan:
// agents/tests/features/home.md.
void main() {
  late DateTime now;
  late int refreshes;

  Future<void> pumpWatcher(WidgetTester tester) async {
    refreshes = 0;
    await tester.pumpWidget(
      DayChangeWatcher(
        clock: () => now,
        onDayChanged: () => refreshes++,
        child: const SizedBox(),
      ),
    );
  }

  testWidgets('coming back on another day refreshes today', (tester) async {
    now = DateTime(2026, 12, 3, 22);
    await pumpWatcher(tester);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    now = DateTime(2026, 12, 4, 8);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(refreshes, 1);
  });

  testWidgets('coming back on the same day changes nothing', (tester) async {
    now = DateTime(2026, 12, 3, 9);
    await pumpWatcher(tester);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    now = DateTime(2026, 12, 3, 21);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(refreshes, 0);
  });

  testWidgets('midnight refreshes today while the app stays open', (
    tester,
  ) async {
    now = DateTime(2026, 12, 3, 23, 59, 58);
    await pumpWatcher(tester);

    now = DateTime(2026, 12, 4, 0, 0, 1);
    await tester.pump(const Duration(seconds: 4));
    expect(refreshes, 1);

    // The next midnight is scheduled too.
    now = DateTime(2026, 12, 5, 0, 0, 1);
    await tester.pump(const Duration(hours: 24, seconds: 2));
    expect(refreshes, 2);
  });

  testWidgets('the app watches for a new day', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const NutriVisionApp());
    await tester.pump();

    expect(find.byType(DayChangeWatcher), findsOneWidget);
  });
}
