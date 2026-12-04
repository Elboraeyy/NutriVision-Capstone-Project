import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision_capstone_project/core/theme/app_colors.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/profile/presentation/widgets/sign_out_dialog.dart';

// Sign-out confirmation dialog. Plan: agents/tests/features/sign_out_dialog.md.

/// Opens the dialog from a host button and records what it returns.
Future<List<bool?>> _open(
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

  final results = <bool?>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async =>
                  results.add(await showSignOutConfirmationDialog(context)),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
  return results;
}

void main() {
  testWidgets('shows the Figma content', (tester) async {
    await _open(tester);

    expect(find.byType(SignOutConfirmationDialog), findsOneWidget);
    expect(find.text('Sign out?'), findsOneWidget);
    expect(
      find.text(
        'You’ll be signed out of your NutriVision account. Your data and '
        'preferences will be saved.',
      ),
      findsOneWidget,
    );
    expect(find.text('Sign out'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.byTooltip('Close'), findsOneWidget);

    final signOut = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(
      signOut.style?.backgroundColor?.resolve(<WidgetState>{}),
      AppColors.errorRed,
    );
  });

  testWidgets('the title names the dialog for screen readers', (tester) async {
    await _open(tester);

    expect(
      tester.getSemantics(find.text('Sign out?')),
      containsSemantics(isHeader: true, namesRoute: true),
    );
  });

  testWidgets('"Sign out" confirms', (tester) async {
    final results = await _open(tester);

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();

    expect(results, [true]);
    expect(find.byType(SignOutConfirmationDialog), findsNothing);
  });

  testWidgets('"Cancel" declines', (tester) async {
    final results = await _open(tester);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(results, [false]);
  });

  testWidgets('the close button declines', (tester) async {
    final results = await _open(tester);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    expect(results, [false]);
  });

  testWidgets('tapping outside dismisses without a choice', (tester) async {
    final results = await _open(tester);

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    expect(results, [null]);
  });

  group('no overflow', () {
    for (final size in const [Size(320, 568), Size(390, 844), Size(430, 932)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${size.width.toInt()}×${size.height.toInt()} @ $scale', (
          tester,
        ) async {
          await _open(tester, size: size, textScale: scale);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
