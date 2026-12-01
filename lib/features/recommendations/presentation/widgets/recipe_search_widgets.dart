import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_action_button.dart';

// Recipe Search sections, matching the Figma "Recipe Search & Filters" frame
// (206:6745) at the 390 reference width. See
// docs/figma/recommendations/recipe-search-filters/design-notes.md. The
// header, search bar and recipe card come from discover_widgets.dart.

/// "Refine your recipes" card: ingredient input and chips, calorie and
/// protein sliders, and the "Show N recipes" action.
class RecipeRefinePanel extends StatelessWidget {
  const RecipeRefinePanel({
    super.key,
    required this.selectedIngredients,
    required this.suggestions,
    required this.onIngredientAdded,
    required this.onIngredientToggled,
    required this.maxCalories,
    required this.onCaloriesChanged,
    required this.minProtein,
    required this.onProteinChanged,
    required this.onReset,
    required this.onShowResults,
    required this.matchesCount,
  });

  final List<String> selectedIngredients;

  /// Pantry ideas shown as unselected chips while nothing is selected.
  final List<String> suggestions;
  final ValueChanged<String> onIngredientAdded;
  final ValueChanged<String> onIngredientToggled;
  final int maxCalories;
  final ValueChanged<int> onCaloriesChanged;
  final int minProtein;
  final ValueChanged<int> onProteinChanged;
  final VoidCallback onReset;
  final VoidCallback onShowResults;
  final int matchesCount;

  static const int minCalories = 100;
  static const int maxCaloriesLimit = 800;
  static const int maxProteinLimit = 50;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final showSuggestions = selectedIngredients.isEmpty;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(v(16), v(16), v(16), v(16)),
      decoration: BoxDecoration(
        color: AppColors.surfaceGreen,
        borderRadius: BorderRadius.circular(v(30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    'Refine your recipes',
                    style: TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: AppResponsive.font(context, 19),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              TextButton(
                onPressed: onReset,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.darkGreen,
                  minimumSize: Size(v(44), v(44)),
                  padding: EdgeInsets.symmetric(horizontal: v(4)),
                ),
                child: Text(
                  'Reset',
                  semanticsLabel: 'Reset filters',
                  style: TextStyle(
                    fontSize: AppResponsive.font(context, 15),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const _RefineLabel('Ingredients you have', top: 8),
          _IngredientInput(onSubmitted: onIngredientAdded),
          SizedBox(height: v(12)),
          Wrap(
            spacing: v(8),
            runSpacing: v(8),
            children: [
              for (final item in selectedIngredients)
                _IngredientChip(
                  label: item,
                  selected: true,
                  onTap: () => onIngredientToggled(item),
                ),
              if (showSuggestions)
                for (final item in suggestions)
                  _IngredientChip(
                    label: item,
                    selected: false,
                    onTap: () => onIngredientToggled(item),
                  ),
            ],
          ),
          SizedBox(height: v(12)),
          Text(
            showSuggestions
                ? 'Example pantry selections · Edit anytime'
                : 'Your pantry selections · Tap one to remove it',
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 13),
            ),
          ),
          SizedBox(height: v(8)),
          RecipeFilterSlider(
            label: 'Calories',
            valueLabel: 'Up to $maxCalories kcal',
            value: maxCalories,
            min: minCalories,
            max: maxCaloriesLimit,
            divisions: 14,
            minLabel: '$minCalories kcal',
            maxLabel: '$maxCaloriesLimit kcal',
            onChanged: onCaloriesChanged,
          ),
          RecipeFilterSlider(
            label: 'Protein',
            valueLabel: 'At least $minProtein g',
            value: minProtein,
            min: 0,
            max: maxProteinLimit,
            divisions: 10,
            minLabel: '0 g',
            maxLabel: '$maxProteinLimit g+',
            highlightAbove: true,
            onChanged: onProteinChanged,
          ),
          SizedBox(height: v(12)),
          AppActionButton(
            label:
                'Show $matchesCount ${matchesCount == 1 ? 'recipe' : 'recipes'}',
            icon: Icons.search_rounded,
            onPressed: onShowResults,
          ),
        ],
      ),
    );
  }
}

class _RefineLabel extends StatelessWidget {
  const _RefineLabel(this.text, {this.top = 0});

  final String text;
  final double top;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        top: AppResponsive.value(context, top),
        bottom: AppResponsive.value(context, 12),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.darkGreen,
          fontSize: AppResponsive.font(context, 16),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// White pill field; submitting adds the ingredient and clears the field.
class _IngredientInput extends StatefulWidget {
  const _IngredientInput({required this.onSubmitted});

  final ValueChanged<String> onSubmitted;

  @override
  State<_IngredientInput> createState() => _IngredientInputState();
}

class _IngredientInputState extends State<_IngredientInput> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return;
    widget.onSubmitted(value);
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(v(30)),
      borderSide: const BorderSide(color: AppColors.borderGreen),
    );
    return TextField(
      controller: _controller,
      textInputAction: TextInputAction.done,
      textCapitalization: TextCapitalization.sentences,
      onSubmitted: _submit,
      style: TextStyle(
        color: AppColors.darkGreen,
        fontSize: AppResponsive.font(context, 15),
      ),
      decoration: InputDecoration(
        hintText: 'Add an ingredient',
        hintStyle: TextStyle(
          color: AppColors.mutedGreen,
          fontSize: AppResponsive.font(context, 15),
        ),
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        contentPadding: EdgeInsets.symmetric(
          horizontal: v(18),
          vertical: v(14),
        ),
        prefixIcon: Padding(
          padding: EdgeInsets.only(left: v(8)),
          child: Icon(
            Icons.search_rounded,
            color: AppColors.darkGreen,
            size: v(24),
          ),
        ),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: const BorderSide(color: AppColors.green, width: 1.5),
        ),
      ),
    );
  }
}

/// Selected ingredient (green, ✓) or a suggestion (outlined, +).
class _IngredientChip extends StatelessWidget {
  const _IngredientChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final foreground = selected ? AppColors.cream : AppColors.darkGreen;
    return Semantics(
      button: true,
      selected: selected,
      label: selected
          ? '$label, selected. Remove ingredient'
          : 'Add $label to ingredients',
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.green : Colors.white,
        shape: StadiumBorder(
          side: selected
              ? BorderSide.none
              : const BorderSide(color: AppColors.borderGreen),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: v(34)),
            child: Padding(
              padding: EdgeInsets.fromLTRB(v(10), v(6), v(14), v(6)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    selected ? Icons.check_rounded : Icons.add_rounded,
                    color: selected ? AppColors.lime : AppColors.darkGreen,
                    size: v(16),
                  ),
                  SizedBox(width: v(6)),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: foreground,
                        fontSize: AppResponsive.font(context, 14),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Labelled slider with its current value and range end labels.
///
/// [highlightAbove] colours the track from the thumb to the maximum, for
/// "at least" filters.
class RecipeFilterSlider extends StatelessWidget {
  const RecipeFilterSlider({
    super.key,
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.minLabel,
    required this.maxLabel,
    required this.onChanged,
    this.highlightAbove = false,
  });

  final String label;
  final String valueLabel;
  final int value;
  final int min;
  final int max;
  final int divisions;
  final String minLabel;
  final String maxLabel;
  final ValueChanged<int> onChanged;
  final bool highlightAbove;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final rangeStyle = TextStyle(
      color: AppColors.mutedGreen,
      fontSize: AppResponsive.font(context, 13),
    );
    return Padding(
      padding: EdgeInsets.only(top: v(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: AppResponsive.font(context, 16),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                SizedBox(width: v(8)),
                Text(
                  valueLabel,
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 15),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: v(6)),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: v(4),
              activeTrackColor: highlightAbove
                  ? AppColors.trackGreen
                  : AppColors.darkGreen,
              inactiveTrackColor: highlightAbove
                  ? AppColors.darkGreen
                  : AppColors.trackGreen,
              activeTickMarkColor: Colors.transparent,
              inactiveTickMarkColor: Colors.transparent,
              overlayColor: AppColors.lime.withValues(alpha: .25),
              thumbShape: _RingThumbShape(radius: v(9), ring: v(2)),
              overlayShape: RoundSliderOverlayShape(overlayRadius: v(18)),
              trackShape: const _EdgeToEdgeTrackShape(),
              showValueIndicator: ShowValueIndicator.never,
            ),
            child: MergeSemantics(
              child: Semantics(
                label: label,
                child: Slider(
                  value: value.clamp(min, max).toDouble(),
                  min: min.toDouble(),
                  max: max.toDouble(),
                  divisions: divisions,
                  semanticFormatterCallback: (_) => valueLabel,
                  onChanged: (next) => onChanged(next.round()),
                ),
              ),
            ),
          ),
          ExcludeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(minLabel, style: rangeStyle),
                Text(maxLabel, style: rangeStyle),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Track that spans the full slider width, so the ends line up with the
/// range labels below it.
class _EdgeToEdgeTrackShape extends RoundedRectSliderTrackShape {
  const _EdgeToEdgeTrackShape();

  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) {
    final height = sliderTheme.trackHeight ?? 4;
    final top = offset.dy + (parentBox.size.height - height) / 2;
    return Rect.fromLTWH(offset.dx, top, parentBox.size.width, height);
  }
}

/// Lime thumb with a dark green ring.
class _RingThumbShape extends SliderComponentShape {
  const _RingThumbShape({required this.radius, required this.ring});

  final double radius;
  final double ring;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      Size.fromRadius(radius);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final canvas = context.canvas;
    canvas.drawCircle(center, radius, Paint()..color = AppColors.darkGreen);
    canvas.drawCircle(center, radius - ring, Paint()..color = AppColors.lime);
  }
}

/// Notice shown when the screen is opened to replace a planned meal.
class RecipeReplaceNotice extends StatelessWidget {
  const RecipeReplaceNotice({super.key});

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: v(16), vertical: v(12)),
      decoration: BoxDecoration(
        color: AppColors.softGreen,
        borderRadius: BorderRadius.circular(v(20)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.swap_horiz_rounded,
            color: AppColors.darkGreen,
            size: v(20),
          ),
          SizedBox(width: v(10)),
          Expanded(
            child: Text(
              'Tap “Use for plan” on a matching recipe to swap it into your '
              'plan.',
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 13),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Use for plan" action under a recipe card in replace mode.
class RecipeUseForPlanButton extends StatelessWidget {
  const RecipeUseForPlanButton({
    super.key,
    required this.recipeTitle,
    required this.onPressed,
  });

  final String recipeTitle;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Semantics(
      button: true,
      label: 'Use $recipeTitle for your plan',
      excludeSemantics: true,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(Icons.check_circle_outline_rounded, size: v(18)),
        label: Text(
          'Use for plan',
          style: TextStyle(
            fontSize: AppResponsive.font(context, 14),
            fontWeight: FontWeight.w700,
          ),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.darkGreen,
          side: const BorderSide(color: AppColors.borderGreen),
          shape: const StadiumBorder(),
          minimumSize: Size(0, v(44)),
          padding: EdgeInsets.symmetric(horizontal: v(16)),
        ),
      ),
    );
  }
}
