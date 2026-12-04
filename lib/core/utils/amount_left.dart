import 'package:intl/intl.dart';

final _number = NumberFormat.decimalPattern();

/// What is left of [goal] after [consumed] ("80 g left"), "Goal reached",
/// or how far over it is ("25 g over"), so nobody has to subtract (owner
/// request, 2026-12-03). Empty when there is no goal.
String amountLeftLabel(int consumed, int goal, {String unit = 'g'}) {
  if (goal <= 0) return '';
  final difference = goal - consumed;
  if (difference > 0) return '${_number.format(difference)} $unit left';
  if (difference == 0) return 'Goal reached';
  return '${_number.format(-difference)} $unit over';
}
