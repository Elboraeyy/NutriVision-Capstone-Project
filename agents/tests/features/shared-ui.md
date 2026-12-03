# Shared UI Test Plan

## Acceptance matrix

- [ ] Theme tokens render consistently across features.
- [ ] Responsive helpers work at narrow, normal, and wide widths.
- [ ] Overlay scaffold preserves transparent header space and scroll behavior.
- [ ] Shared buttons and fields expose meaningful labels and tap targets.
- [ ] AppToast renders success, error, warning, and info variants correctly.
- [ ] No feature creates a duplicate of an existing shared control.

## Required executable coverage

- [ ] Widget tests for each shared control changed.
- [ ] Responsive widget tests for changed layout constraints.
- [ ] Accessibility/semantics checks for important controls.
- [ ] Visual/manual review against the NutriVision design language.

## Progress colours by goal (2026-12-03)

Owner request: bars and rings show how close the day is to its goal.
`AppProgressColors.of(value, target, base:)` in `lib/core/theme/` returns the
screen's usual colour under 60 %, amber from 60 %, orange from 85 % up to the
goal, and red over it. Used by the Home calorie ring and macro tiles, the
Food diary macro tiles, the Progress nutrient bars, the planned / draft daily
totals, and the meal saved sheet. Water keeps its own colour (reaching the
water goal is good). The value and goal stay written next to every bar, so
colour is never the only sign.

Executable tests: `test/features/progress_colors_test.dart` (thresholds, and
the draft daily totals from the owner's screenshot: protein 91/155 base,
carbs 260/207 red, fat 49/69 amber).
