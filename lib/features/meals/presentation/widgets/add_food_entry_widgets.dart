import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../nutrition/domain/entities/food_nutrition_item.dart';
import '../../domain/entities/logged_meal.dart';
import '../../../../core/utils/kitchen_units.dart';

// Sections of the food entry screen ("Your food entry"), matching the Figma
// "Add Manually" frame (206:7112) at the 390 reference width. See
// docs/figma/meals/add-manually/design-notes.md.

const double _kRowRadius = 18;
const double _kFieldRadius = 16;

/// Section heading, e.g. "Find your food".
class AddFoodSectionTitle extends StatelessWidget {
  const AddFoodSectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.darkGreen,
          fontSize: AppResponsive.font(context, 20),
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Small muted caption, e.g. "Food database · Estimates per 100 g".
class AddFoodCaption extends StatelessWidget {
  const AddFoodCaption(this.text, {super.key, this.textAlign});

  final String text;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: textAlign,
      style: TextStyle(
        color: AppColors.mutedGreen,
        fontSize: AppResponsive.font(context, 13),
      ),
    );
  }
}

/// White pill search field with a search icon and a clear action.
class AddFoodSearchField extends StatelessWidget {
  const AddFoodSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppResponsive.value(context, 30)),
      borderSide: const BorderSide(color: AppColors.borderGreen),
    );
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: TextStyle(
        color: AppColors.darkGreen,
        fontSize: AppResponsive.font(context, 16),
      ),
      decoration: InputDecoration(
        hintText: 'Search foods',
        hintStyle: TextStyle(
          color: AppColors.mutedGreen,
          fontSize: AppResponsive.font(context, 16),
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: EdgeInsets.symmetric(
          vertical: AppResponsive.value(context, 14),
        ),
        prefixIcon: Padding(
          padding: EdgeInsets.only(
            left: AppResponsive.value(context, 16),
            right: AppResponsive.value(context, 8),
          ),
          child: Icon(
            Icons.search_rounded,
            color: AppColors.darkGreen,
            size: AppResponsive.value(context, 24),
          ),
        ),
        prefixIconConstraints: const BoxConstraints(),
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) => value.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: onClear,
                  icon: Icon(
                    Icons.close_rounded,
                    color: AppColors.darkGreen,
                    size: AppResponsive.value(context, 22),
                  ),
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

/// "Meals" | "Favorites" segmented control.
/// Where Add food lists from: the food database, starred foods, or meals
/// logged before.
enum AddFoodSource { meals, favorites, eatenBefore }

class AddFoodSourceTabs extends StatelessWidget {
  const AddFoodSourceTabs({
    super.key,
    required this.source,
    required this.onChanged,
  });

  final AddFoodSource source;
  final ValueChanged<AddFoodSource> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(AppResponsive.value(context, 4)),
      decoration: BoxDecoration(
        color: AppColors.softGreen,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 30)),
      ),
      child: Row(
        children: [
          for (final (value, label) in const [
            (AddFoodSource.meals, 'Meals'),
            (AddFoodSource.favorites, 'Favorites'),
            (AddFoodSource.eatenBefore, 'Eaten before'),
          ])
            Expanded(
              child: _SourceTab(
                label: label,
                selected: source == value,
                onTap: () => onChanged(value),
              ),
            ),
        ],
      ),
    );
  }
}

class _SourceTab extends StatelessWidget {
  const _SourceTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.green : Colors.transparent,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: AppResponsive.value(context, 44),
            ),
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? AppColors.cream : AppColors.darkGreen,
                  fontSize: AppResponsive.font(context, 15),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One food database result: name, per-100 g estimate, favourite toggle and
/// selection indicator. Selection is shown by fill, outline and a ✓ icon.
class AddFoodResultRow extends StatelessWidget {
  const AddFoodResultRow({
    super.key,
    required this.item,
    required this.selected,
    required this.favorite,
    required this.onSelect,
    required this.onToggleFavorite,
  });

  final FoodNutritionItem item;
  final bool selected;
  final bool favorite;
  final VoidCallback onSelect;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final kcal = item.caloriesPer100g.round();
    final protein = item.proteinPer100g.round();
    final details = '${item.category} · $kcal kcal · $protein g protein';
    final radius = BorderRadius.circular(
      AppResponsive.value(context, _kRowRadius),
    );
    final indicator = AppResponsive.value(context, 28);

    return Material(
      color: selected ? AppColors.softGreen : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: selected ? AppColors.green : AppColors.borderGreen,
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onSelect,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppResponsive.value(context, 14),
            AppResponsive.value(context, 14),
            AppResponsive.value(context, 14),
            AppResponsive.value(context, 14),
          ),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  selected: selected,
                  label: '${item.name}, $details per 100 grams',
                  excludeSemantics: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: TextStyle(
                          color: AppColors.darkGreen,
                          fontSize: AppResponsive.font(context, 15),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: AppResponsive.value(context, 4)),
                      Text(
                        details,
                        style: TextStyle(
                          color: AppColors.mutedGreen,
                          fontSize: AppResponsive.font(context, 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 8)),
              SizedBox(
                width: AppResponsive.value(context, 44),
                height: AppResponsive.value(context, 44),
                child: IconButton(
                  tooltip: favorite
                      ? 'Remove ${item.name} from favorites'
                      : 'Add ${item.name} to favorites',
                  onPressed: onToggleFavorite,
                  padding: EdgeInsets.zero,
                  style: IconButton.styleFrom(
                    shape: const CircleBorder(
                      side: BorderSide(color: AppColors.borderGreen),
                    ),
                  ),
                  icon: Icon(
                    favorite ? Icons.star_rounded : Icons.star_border_rounded,
                    color: AppColors.darkGreen,
                    size: AppResponsive.value(context, 22),
                  ),
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 12)),
              ExcludeSemantics(
                child: Container(
                  width: indicator,
                  height: indicator,
                  decoration: BoxDecoration(
                    color: selected ? AppColors.green : AppColors.cream,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    selected ? Icons.check_rounded : Icons.add_rounded,
                    size: AppResponsive.value(context, 18),
                    color: selected ? AppColors.cream : AppColors.darkGreen,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown when the search or favourites list is empty. [action] is optional,
/// e.g. "Create custom food" for an empty search in Meals.
class AddFoodEmptyResults extends StatelessWidget {
  const AddFoodEmptyResults({
    super.key,
    required this.message,
    this.hint,
    this.action,
  });

  final String message;
  final String? hint;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(AppResponsive.value(context, 18)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(
          AppResponsive.value(context, _kRowRadius),
        ),
        border: Border.all(color: AppColors.borderGreen),
      ),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 15),
              fontWeight: FontWeight.w700,
            ),
          ),
          if (hint != null) ...[
            SizedBox(height: AppResponsive.value(context, 6)),
            Text(
              hint!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.mutedGreen,
                fontSize: AppResponsive.font(context, 13),
                height: 1.4,
              ),
            ),
          ],
          if (action != null) ...[
            SizedBox(height: AppResponsive.value(context, 10)),
            action!,
          ],
        ],
      ),
    );
  }
}

/// "Show all N results" link that opens the full results screen.
class AddFoodShowAllLink extends StatelessWidget {
  const AddFoodShowAllLink({
    super.key,
    required this.count,
    required this.onPressed,
  });

  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Show all $count results',
      hint: 'Opens the full results list',
      onTap: onPressed,
      excludeSemantics: true,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: AppColors.darkGreen,
          minimumSize: Size(0, AppResponsive.value(context, 44)),
          padding: EdgeInsets.symmetric(
            horizontal: AppResponsive.value(context, 4),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                'Show all $count results',
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 14),
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
            SizedBox(width: AppResponsive.value(context, 4)),
            Icon(
              Icons.arrow_forward_rounded,
              size: AppResponsive.value(context, 18),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Create custom food" text action.
class AddFoodCustomFoodButton extends StatelessWidget {
  const AddFoodCustomFoodButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.darkGreen,
        minimumSize: Size(0, AppResponsive.value(context, 44)),
        // Lines up with "Show all N results" at the left edge.
        padding: EdgeInsets.symmetric(
          horizontal: AppResponsive.value(context, 4),
        ),
      ),
      icon: Icon(
        Icons.add_circle_outline_rounded,
        size: AppResponsive.value(context, 20),
      ),
      label: Text(
        'Create custom food',
        style: TextStyle(
          fontSize: AppResponsive.font(context, 14),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Bold label shown above a form field, e.g. "Meal" or "Time eaten".
class AddFoodFieldLabel extends StatelessWidget {
  const AddFoodFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.darkGreen,
          fontSize: AppResponsive.font(context, 13),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

BoxDecoration _fieldDecoration(BuildContext context) => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(
    AppResponsive.value(context, _kFieldRadius),
  ),
  border: Border.all(color: AppColors.borderGreen),
);

/// Based on the theme so widgets that replace (not merge) the inherited text
/// style, such as [DropdownButton], keep the app font.
TextStyle _fieldTextStyle(BuildContext context) =>
    (Theme.of(context).textTheme.bodyLarge ?? const TextStyle()).copyWith(
      color: AppColors.darkGreen,
      fontSize: AppResponsive.font(context, 16),
      fontWeight: FontWeight.w400,
    );

/// White outlined dropdown with a label above it.
class AddFoodSelectField extends StatelessWidget {
  const AddFoodSelectField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<String> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AddFoodFieldLabel(label),
        SizedBox(height: AppResponsive.value(context, 8)),
        Semantics(
          label: label,
          child: Container(
            constraints: BoxConstraints(
              minHeight: AppResponsive.value(context, 48),
            ),
            alignment: Alignment.centerLeft,
            padding: EdgeInsets.symmetric(
              horizontal: AppResponsive.value(context, 12),
            ),
            decoration: _fieldDecoration(context),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: value,
                isExpanded: true,
                isDense: true,
                borderRadius: BorderRadius.circular(
                  AppResponsive.value(context, _kFieldRadius),
                ),
                dropdownColor: Colors.white,
                style: _fieldTextStyle(context),
                icon: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: AppColors.darkGreen,
                  size: AppResponsive.value(context, 24),
                ),
                items: [
                  for (final option in options)
                    DropdownMenuItem(
                      value: option,
                      child: Text(unitLabel(option)),
                    ),
                ],
                onChanged: (selected) {
                  if (selected != null) onChanged(selected);
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// White outlined field that opens a picker, with a label above it.
class AddFoodTapField extends StatelessWidget {
  const AddFoodTapField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(
      AppResponsive.value(context, _kFieldRadius),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AddFoodFieldLabel(label),
        SizedBox(height: AppResponsive.value(context, 8)),
        Semantics(
          button: true,
          label: '$label, $value. Change',
          excludeSemantics: true,
          child: Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: const BorderSide(color: AppColors.borderGreen),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Container(
                constraints: BoxConstraints(
                  minHeight: AppResponsive.value(context, 48),
                ),
                alignment: Alignment.centerLeft,
                padding: EdgeInsets.symmetric(
                  horizontal: AppResponsive.value(context, 12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _fieldTextStyle(context),
                      ),
                    ),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppColors.darkGreen,
                      size: AppResponsive.value(context, 24),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Portion card for the selected food: amount, unit, live calories and
/// macros, and an allergen notice when the food matches the user's profile.
class AddFoodPortionCard extends StatelessWidget {
  const AddFoodPortionCard({
    super.key,
    required this.food,
    required this.amountController,
    required this.onAmountChanged,
    required this.unit,
    required this.units,
    required this.onUnitChanged,
    required this.matchedAllergens,
  });

  final FoodNutritionItem food;
  final TextEditingController amountController;
  final ValueChanged<String> onAmountChanged;
  final String unit;
  final List<String> units;
  final ValueChanged<String> onUnitChanged;
  final List<String> matchedAllergens;

  @override
  Widget build(BuildContext context) {
    final amount = double.tryParse(amountController.text.trim()) ?? 0;
    final preview = food.calculateFor(amount, unit);
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(
        AppResponsive.value(context, _kFieldRadius),
      ),
      borderSide: const BorderSide(color: AppColors.borderGreen),
    );

    return Container(
      padding: EdgeInsets.all(AppResponsive.value(context, 16)),
      decoration: BoxDecoration(
        color: AppColors.surfaceGreen,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Portion for ${food.name}',
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 15),
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 12)),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const AddFoodFieldLabel('Amount'),
                    SizedBox(height: AppResponsive.value(context, 8)),
                    Semantics(
                      label: 'Amount in $unit',
                      child: TextField(
                        controller: amountController,
                        onChanged: onAmountChanged,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        style: _fieldTextStyle(context),
                        decoration: InputDecoration(
                          isDense: true,
                          filled: true,
                          fillColor: Colors.white,
                          hintText: 'Amount',
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: AppResponsive.value(context, 12),
                            vertical: AppResponsive.value(context, 13),
                          ),
                          border: fieldBorder,
                          enabledBorder: fieldBorder,
                          focusedBorder: fieldBorder.copyWith(
                            borderSide: const BorderSide(
                              color: AppColors.green,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 12)),
              Expanded(
                child: AddFoodSelectField(
                  label: 'Unit',
                  value: unit,
                  options: units,
                  onChanged: onUnitChanged,
                ),
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 12)),
          Semantics(
            label:
                '${preview.calories} kilocalories, protein '
                '${preview.protein.round()} grams, carbs '
                '${preview.carbs.round()} grams, fat ${preview.fat.round()} '
                'grams',
            excludeSemantics: true,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppResponsive.value(context, 8),
              runSpacing: AppResponsive.value(context, 4),
              children: [
                Text(
                  '${preview.calories} kcal',
                  style: TextStyle(
                    color: AppColors.green,
                    fontSize: AppResponsive.font(context, 20),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'P ${preview.protein.round()} g · '
                  'C ${preview.carbs.round()} g · '
                  'F ${preview.fat.round()} g',
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 13),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (matchedAllergens.isNotEmpty) ...[
            SizedBox(height: AppResponsive.value(context, 12)),
            Container(
              padding: EdgeInsets.all(AppResponsive.value(context, 12)),
              decoration: BoxDecoration(
                color: AppColors.peach,
                borderRadius: BorderRadius.circular(
                  AppResponsive.value(context, 14),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: AppColors.darkGreen,
                    size: AppResponsive.value(context, 20),
                    semanticLabel: 'Allergen',
                  ),
                  SizedBox(width: AppResponsive.value(context, 8)),
                  Expanded(
                    child: Text(
                      'Allergen alert: matches '
                      '${matchedAllergens.join(', ')} in your profile.',
                      style: TextStyle(
                        color: AppColors.darkGreen,
                        fontSize: AppResponsive.font(context, 13),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// White outlined input style for the "Create custom food" dialog, matching
/// the other Add Manually fields.
InputDecoration addFoodDialogInputDecoration(
  String label, {
  String? errorText,
}) {
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(_kFieldRadius),
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
    labelText: label,
    errorText: errorText,
    filled: true,
    fillColor: Colors.white,
    labelStyle: const TextStyle(color: AppColors.mutedGreen),
    floatingLabelStyle: const TextStyle(color: AppColors.darkGreen),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    enabledBorder: border(AppColors.borderGreen),
    focusedBorder: border(AppColors.green, 1.5),
    errorBorder: border(Colors.red.shade700),
    focusedErrorBorder: border(Colors.red.shade700, 1.5),
  );
}

/// Light pill beside the main action ("Edit entry" next to "Confirm"): the
/// same 52 height as [AppPrimaryPillButton], surface green with a border.
class AddFoodSecondaryButton extends StatelessWidget {
  const AddFoodSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: AppColors.surfaceGreen,
        shape: const StadiumBorder(
          side: BorderSide(color: AppColors.borderGreen),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            height: AppResponsive.value(context, 52),
            child: Center(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: AppResponsive.value(context, 12),
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 15),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Eaten before": meals logged before, each with a "+" that logs it again.
class AddFoodEatenBeforeList extends StatelessWidget {
  const AddFoodEatenBeforeList({
    super.key,
    required this.meals,
    required this.onLogAgain,
  });

  final List<LoggedMeal> meals;

  /// Null while a save is running.
  final ValueChanged<LoggedMeal>? onLogAgain;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    if (meals.isEmpty) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: v(12)),
        child: Text(
          'Meals you log show here, so you can log them again.',
          style: TextStyle(
            color: AppColors.mutedGreen,
            fontSize: AppResponsive.font(context, 13),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final meal in meals) ...[
          _EatenBeforeRow(
            meal: meal,
            onLogAgain: onLogAgain == null ? null : () => onLogAgain!(meal),
          ),
          SizedBox(height: v(8)),
        ],
      ],
    );
  }
}

class _EatenBeforeRow extends StatelessWidget {
  const _EatenBeforeRow({required this.meal, required this.onLogAgain});

  final LoggedMeal meal;
  final VoidCallback? onLogAgain;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Container(
      padding: EdgeInsets.fromLTRB(v(16), v(10), v(8), v(10)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(v(_kRowRadius)),
        border: Border.all(color: AppColors.borderGreen),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  meal.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 15),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: v(3)),
                Text(
                  '${meal.category} · ${meal.nutrition.calories} kcal · '
                  '${meal.nutrition.proteinGrams} g protein',
                  style: TextStyle(
                    color: AppColors.mutedGreen,
                    fontSize: AppResponsive.font(context, 12),
                  ),
                ),
              ],
            ),
          ),
          Semantics(
            button: true,
            enabled: onLogAgain != null,
            label: 'Log ${meal.name} again',
            excludeSemantics: true,
            child: IconButton(
              onPressed: onLogAgain,
              tooltip: 'Log again',
              constraints: BoxConstraints.tight(Size.square(v(48))),
              icon: Container(
                width: v(36),
                height: v(36),
                decoration: const BoxDecoration(
                  color: AppColors.green,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.add_rounded,
                  color: AppColors.lime,
                  size: v(22),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
