import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/core/utils/amount_left.dart';

// Owner request, 2026-12-03: show what is left of a goal (or how far over it
// is) so nobody has to subtract. Plan: agents/tests/features/shared-ui.md.
void main() {
  test('left, reached, and over', () {
    expect(amountLeftLabel(120, 200), '80 g left');
    expect(amountLeftLabel(200, 200), 'Goal reached');
    expect(amountLeftLabel(225, 200), '25 g over');
    expect(amountLeftLabel(500, 2000, unit: 'kcal'), '1,500 kcal left');
    expect(amountLeftLabel(10, 0), '');
  });
}
