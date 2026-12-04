import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/core/widgets/app_motion.dart';

// Owner request, 2026-12-04: animations across the app that feel premium,
// and none when the system asks for reduced motion.
Widget _app(Widget child, {bool reduced = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduced),
    child: Scaffold(body: Center(child: child)),
  ),
);

double _opacity(WidgetTester tester, Finder child) {
  final fades = tester.widgetList<Opacity>(
    find.ancestor(of: child, matching: find.byType(Opacity)),
  );
  return fades.fold(1.0, (o, f) => o * f.opacity);
}

void main() {
  group('AppEntrance', () {
    testWidgets('fades and rises in once, then rests', (tester) async {
      await tester.pumpWidget(_app(const AppEntrance(child: Text('Card'))));
      expect(_opacity(tester, find.text('Card')), lessThan(.1));

      await tester.pump(const Duration(milliseconds: 200));
      final mid = _opacity(tester, find.text('Card'));
      expect(mid, greaterThan(0));
      expect(mid, lessThan(1));

      await tester.pump(const Duration(milliseconds: 400));
      expect(_opacity(tester, find.text('Card')), 1);
      expect(
        find.ancestor(of: find.text('Card'), matching: find.byType(Opacity)),
        findsNothing,
      );
    });

    testWidgets('later items in a list start later', (tester) async {
      await tester.pumpWidget(
        _app(
          Column(children: AppEntrance.list([Text('A'), Text('B'), Text('C')])),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));

      final a = _opacity(tester, find.text('A'));
      final c = _opacity(tester, find.text('C'));
      expect(a, greaterThan(c));

      await tester.pump(const Duration(seconds: 1));
      expect(_opacity(tester, find.text('C')), 1);
    });

    testWidgets('shows at once with reduced motion', (tester) async {
      await tester.pumpWidget(
        _app(const AppEntrance(index: 5, child: Text('Card')), reduced: true),
      );
      expect(_opacity(tester, find.text('Card')), 1);
    });
  });

  group('AppPressable', () {
    testWidgets('shrinks while pressed and the tap still arrives', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          AppPressable(
            child: TextButton(
              onPressed: () => taps++,
              child: const Text('Save'),
            ),
          ),
        ),
      );
      double scale() =>
          tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Save')),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(scale(), lessThan(1));

      await gesture.up();
      await tester.pump(const Duration(milliseconds: 300));
      expect(scale(), 1);
      expect(taps, 1);
    });

    testWidgets('does nothing when disabled or with reduced motion', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const AppPressable(enabled: false, child: Text('Off'))),
      );
      expect(find.byType(AnimatedScale), findsNothing);

      await tester.pumpWidget(
        _app(const AppPressable(child: Text('On')), reduced: true),
      );
      expect(find.byType(AnimatedScale), findsNothing);
    });
  });

  group('AppAnimatedProgress', () {
    testWidgets('fills from zero to the value', (tester) async {
      final seen = <double>[];
      await tester.pumpWidget(
        _app(
          AppAnimatedProgress(
            value: .8,
            builder: (context, value) {
              seen.add(value);
              return LinearProgressIndicator(value: value);
            },
          ),
        ),
      );
      expect(seen.first, 0);
      await tester.pump(const Duration(milliseconds: 300));
      expect(seen.last, greaterThan(0));
      expect(seen.last, lessThan(.8));
      await tester.pump(const Duration(seconds: 1));
      expect(seen.last, closeTo(.8, 1e-9));
    });

    testWidgets('shows the value at once with reduced motion', (tester) async {
      double? shown;
      await tester.pumpWidget(
        _app(
          AppAnimatedProgress(
            value: .5,
            builder: (context, value) {
              shown = value;
              return const SizedBox();
            },
          ),
          reduced: true,
        ),
      );
      expect(shown, .5);
    });
  });

  group('AppAnimatedCount', () {
    Widget count(int value) => _app(
      AppAnimatedCount(
        value: value,
        builder: (context, shown) => Text('$shown kcal'),
      ),
    );

    testWidgets('appears at its value, then counts to a new one', (
      tester,
    ) async {
      await tester.pumpWidget(count(100));
      expect(find.text('100 kcal'), findsOneWidget);

      await tester.pumpWidget(count(600));
      await tester.pump(const Duration(milliseconds: 200));
      final text = tester.widget<Text>(find.byType(Text)).data!;
      final mid = int.parse(text.split(' ').first);
      expect(mid, greaterThan(100));
      expect(mid, lessThan(600));

      await tester.pump(const Duration(seconds: 1));
      expect(find.text('600 kcal'), findsOneWidget);
    });

    testWidgets('jumps from 0, when the data has just loaded', (tester) async {
      await tester.pumpWidget(count(0));
      await tester.pumpWidget(count(1240));
      expect(find.text('1240 kcal'), findsOneWidget);
    });
  });
}
