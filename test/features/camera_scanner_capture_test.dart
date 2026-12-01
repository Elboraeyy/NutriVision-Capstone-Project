// Scanner capture buttons: rest as the light-green tile, morph into the
// dark-green shutter while pressed. Plan: agents/tests/features/home_scan_flow.md.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision_capstone_project/core/theme/app_colors.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/camera_scanner_screen.dart';

const _labels = ['Choose photo', 'Take photo'];

void _setViewport(WidgetTester tester, Size size, {double textScale = 1}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<void> _pumpScanner(
  WidgetTester tester, {
  VoidCallback? onChoosePhoto,
  VoidCallback? onTakePhoto,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: CameraScannerScreen(
        onChoosePhoto: onChoosePhoto ?? () {},
        onTakePhoto: onTakePhoto ?? () {},
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Color? _tileColor(WidgetTester tester, String label) {
  final container = tester.widget<AnimatedContainer>(
    find.byKey(ValueKey('captureTile.$label')),
  );
  return (container.decoration as BoxDecoration?)?.color;
}

double _ringOpacity(WidgetTester tester, String label) => tester
    .widget<AnimatedOpacity>(find.byKey(ValueKey('captureRing.$label')))
    .opacity;

Color? _iconColor(WidgetTester tester, String label) => tester
    .widget<Icon>(
      find.descendant(
        of: find.byKey(ValueKey('captureTile.$label')),
        matching: find.byType(Icon),
      ),
    )
    .color;

void main() {
  testWidgets('both capture buttons rest as the light-green tile', (
    tester,
  ) async {
    _setViewport(tester, const Size(390, 844));
    await _pumpScanner(tester);

    for (final label in _labels) {
      expect(_tileColor(tester, label), AppColors.softGreen);
      expect(_iconColor(tester, label), AppColors.green);
      expect(_ringOpacity(tester, label), 0);
    }
  });

  for (final label in _labels) {
    testWidgets('$label morphs into the shutter while pressed', (tester) async {
      _setViewport(tester, const Size(390, 844));
      await _pumpScanner(tester);

      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
        tester.getCenter(find.bySemanticsLabel(label)),
      );
      await tester.pumpAndSettle();

      expect(_tileColor(tester, label), AppColors.green);
      expect(_iconColor(tester, label), AppColors.lime);
      expect(_ringOpacity(tester, label), 1);
      final other = _labels.firstWhere((l) => l != label);
      expect(_tileColor(tester, other), AppColors.softGreen);

      // Dragging away cancels the press and restores the tile.
      await gesture.moveBy(const Offset(0, 300));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_tileColor(tester, label), AppColors.softGreen);
      expect(_ringOpacity(tester, label), 0);
    });
  }

  testWidgets('tap runs the callback once, after the morph', (tester) async {
    _setViewport(tester, const Size(390, 844));
    var taps = 0;
    await _pumpScanner(tester, onTakePhoto: () => taps++);

    await tester.ensureVisible(find.text('Take photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Take photo'));
    await tester.tap(find.bySemanticsLabel('Take photo'));
    await tester.pump();

    expect(taps, 0);
    expect(_tileColor(tester, 'Take photo'), AppColors.green);

    await tester.pump(const Duration(milliseconds: 200));
    expect(taps, 1);

    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(_tileColor(tester, 'Take photo'), AppColors.softGreen);
  });

  for (final size in const [Size(320, 568), Size(430, 932)]) {
    for (final scale in const [1.0, 1.3]) {
      testWidgets('pressed state has no overflow at $size @ $scale', (
        tester,
      ) async {
        _setViewport(tester, size, textScale: scale);
        await _pumpScanner(tester);

        await tester.ensureVisible(find.text('Take photo'));
        await tester.pumpAndSettle();
        final gesture = await tester.startGesture(
          tester.getCenter(find.bySemanticsLabel('Take photo')),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }
}
