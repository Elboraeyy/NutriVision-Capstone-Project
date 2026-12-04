import 'package:flutter/painting.dart';

import 'app_colors.dart';

/// Shared NutriVision shadows, so floating surfaces look the same everywhere
/// (owner request, 2026-12-04).
abstract final class AppShadows {
  /// Surfaces that float above the page: the navigation bar, the Home
  /// nutrition card, and the pinned summary card.
  static final List<BoxShadow> floating = [
    BoxShadow(
      color: AppColors.darkGreen.withValues(alpha: .12),
      blurRadius: 22,
      offset: const Offset(0, 6),
    ),
  ];
}
