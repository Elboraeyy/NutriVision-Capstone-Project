import 'package:flutter/painting.dart';

import 'app_colors.dart';

/// Progress colours by how close a value is to its goal (owner request,
/// 2026-12-03): the base colour while far from the goal, amber from 60 %,
/// orange from 85 % up to the goal, and red once it is exceeded.
///
/// The value and goal are always written next to the bar or ring, so the
/// colour is never the only sign of progress.
abstract final class AppProgressColors {
  /// 60–85 % of the goal.
  static const amber = Color(0xFFC98E12);

  /// 85–100 % of the goal.
  static const orange = Color(0xFFD9692B);

  /// Over the goal.
  static const over = AppColors.errorRed;

  /// The colour for [value] of [target]; [base] while under 60 % or when
  /// there is no target.
  static Color of(num value, num target, {Color base = AppColors.green}) {
    if (target <= 0) return base;
    final ratio = value / target;
    if (ratio > 1) return over;
    if (ratio >= .85) return orange;
    if (ratio >= .6) return amber;
    return base;
  }

  /// Darker [amber] for text: at least 4.5:1 on the cream cards.
  static const amberText = Color(0xFF8F6200);

  /// Darker [orange] for text.
  static const orangeText = Color(0xFFA84A18);

  /// Darker [over] for text.
  static const overText = Color(0xFFA8392F);

  /// The text colour for [value] of [target] (owner request, 2026-12-03):
  /// the same steps as [of], in shades that stay readable as text.
  static Color textOf(num value, num target, {Color base = AppColors.green}) {
    final color = of(value, target, base: base);
    if (color == amber) return amberText;
    if (color == orange) return orangeText;
    if (color == over) return overText;
    return base;
  }
}
