import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/core/utils/calendar_days.dart';

// Day stepping by calendar day, not by 24 hours (audit, 2026-12-03). Egypt
// changes the clock at midnight, so its spring day has 23 hours and its
// autumn day 25: "24 hours before Apr 25" is Apr 23, and "24 hours after
// Oct 29" is still Oct 29. Plan: agents/tests/features/shared-ui.md.
void main() {
  group('CalendarDays', () {
    test('steps by calendar day across months and years', () {
      expect(
        CalendarDays.add(DateTime(2026, 4, 25), -1),
        DateTime(2026, 4, 24),
      );
      expect(
        CalendarDays.add(DateTime(2026, 10, 29), 1),
        DateTime(2026, 10, 30),
      );
      expect(CalendarDays.add(DateTime(2026, 3, 1), -1), DateTime(2026, 2, 28));
      expect(CalendarDays.add(DateTime(2026, 12, 31), 1), DateTime(2027, 1, 1));
      expect(CalendarDays.add(DateTime(2028, 3, 1), -1), DateTime(2028, 2, 29));
    });

    test('drops the time of day', () {
      expect(
        CalendarDays.add(DateTime(2026, 4, 24, 23, 30), 1),
        DateTime(2026, 4, 25),
      );
      expect(
        CalendarDays.dateOnly(DateTime(2026, 4, 24, 1)),
        DateTime(2026, 4, 24),
      );
    });

    test('compares calendar days', () {
      expect(
        CalendarDays.isSameDay(
          DateTime(2026, 4, 24, 1),
          DateTime(2026, 4, 24, 23),
        ),
        isTrue,
      );
      expect(
        CalendarDays.isSameDay(
          DateTime(2026, 4, 23, 23),
          DateTime(2026, 4, 24),
        ),
        isFalse,
      );
    });
  });

  // Daylight saving cannot be simulated in a test on every machine, so this
  // guard keeps day stepping on the calendar helper.
  test('no code steps days by 24-hour durations', () {
    final offenders = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (RegExp(
              r'\.(add|subtract)\((const )?Duration\(days:',
            ).hasMatch(line) ||
            line.contains('Duration(hours: 24)')) {
          offenders.add('${file.path}:${i + 1}');
        }
      }
    }
    expect(offenders, isEmpty);
  });
}
