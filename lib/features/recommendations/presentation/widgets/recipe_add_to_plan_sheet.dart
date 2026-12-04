import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_action_button.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../meal_plan/domain/entities/planned_meal.dart';
import '../../../meal_plan/presentation/bloc/meal_plan_bloc.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';
import '../../domain/entities/recipe.dart';
import '../../../../core/utils/calendar_days.dart';

// "Add to Meal Plan" sheet, matching the Figma "Popup Confirmation 2" frame
// (206:8301) at the 390 reference width. See
// docs/figma/recommendations/popup-confirmation-2/design-notes.md.

/// Opens the sheet that schedules [recipe] into the meal plan. It closes
/// after the plan is saved; a failed save keeps it open with an error.
Future<void> showRecipeAddToPlanSheet(
  BuildContext context, {
  required Recipe recipe,
  required MealPlanBloc mealPlanBloc,
}) {
  Set<String> allergies = const {};
  try {
    allergies = BlocProvider.of<OnboardingBloc>(
      context,
      listen: false,
    ).state.profile.activeAllergies;
  } on FlutterError {
    // No onboarding state above (isolated tests).
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cream,
    barrierColor: Colors.black.withValues(alpha: .4),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppResponsive.value(context, 32)),
      ),
    ),
    builder: (_) => RecipeAddToPlanSheet(
      recipe: recipe,
      mealPlanBloc: mealPlanBloc,
      userAllergies: allergies,
    ),
  );
}

/// Meal slots a recipe can be planned into, with their default times.
const recipePlanSlots = <String, String>{
  'Breakfast': '8:00 AM',
  'Lunch': '12:30 PM',
  'Dinner': '7:00 PM',
  'Snack': '4:00 PM',
};

class RecipeAddToPlanSheet extends StatefulWidget {
  const RecipeAddToPlanSheet({
    super.key,
    required this.recipe,
    required this.mealPlanBloc,
    this.userAllergies = const {},
    this.saveTimeout = const Duration(seconds: 10),
  });

  final Recipe recipe;
  final MealPlanBloc mealPlanBloc;
  final Set<String> userAllergies;
  final Duration saveTimeout;

  @override
  State<RecipeAddToPlanSheet> createState() => _RecipeAddToPlanSheetState();
}

class _RecipeAddToPlanSheetState extends State<RecipeAddToPlanSheet> {
  late String _slot;
  int _dayIndex = 0;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _slot = recipePlanSlots.keys.firstWhere(
      (slot) => widget.recipe.mealTypes.any(
        (t) => t.toLowerCase() == slot.toLowerCase(),
      ),
      orElse: () => 'Lunch',
    );
  }

  List<({String label, DateTime date})> get _days {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dayAfter = CalendarDays.add(today, 2);
    return [
      (label: 'Today', date: today),
      (label: 'Tomorrow', date: CalendarDays.add(today, 1)),
      (label: DateFormat('EEE, MMM d').format(dayAfter), date: dayAfter),
    ];
  }

  List<String> get _conflicts => widget.recipe.allergens
      .where(
        (a) => widget.userAllergies.any(
          (ua) => ua.toLowerCase() == a.toLowerCase(),
        ),
      )
      .toList();

  Future<void> _add() async {
    final recipe = widget.recipe;
    final day = _days[_dayIndex];
    final meal = PlannedMeal(
      id: 'plan_${recipe.id}_${day.date.millisecondsSinceEpoch}_$_slot',
      type: _slot,
      time: recipePlanSlots[_slot]!,
      title: recipe.title,
      calories: recipe.calories,
      protein: recipe.protein.replaceAll(' ', ''),
      carbs: recipe.carbs.replaceAll(' ', ''),
      fat: recipe.fat.replaceAll(' ', ''),
      imageUrl: recipe.imageUrl,
      allergens: recipe.allergens.isEmpty
          ? 'No declared allergens'
          : 'Contains: ${recipe.allergens.join(', ')}',
      tileColorHex: _tileColorFor(_slot).toARGB32(),
      recipeId: recipe.id,
    );
    setState(() => _saving = true);
    final bloc = widget.mealPlanBloc;
    final result = bloc.stream
        .firstWhere(
          (s) =>
              s.errorMessage != null ||
              (s.feedbackMessage?.contains(meal.title) ?? false),
        )
        .timeout(widget.saveTimeout);
    bloc.add(MealPlanMealAdded(date: day.date, meal: meal));

    var saved = false;
    try {
      saved = (await result).errorMessage == null;
    } on TimeoutException {
      saved = false;
    } on StateError {
      saved = false; // The bloc closed before answering.
    }
    if (!mounted) return;
    if (saved) {
      final navigator = Navigator.of(context);
      AppToast.show(
        context,
        message: 'Added "${recipe.title}" to $_slot · ${day.label}.',
        type: AppToastType.success,
      );
      navigator.pop();
    } else {
      setState(() => _saving = false);
      AppToast.show(
        context,
        message: 'Couldn’t add the recipe to your plan. Try again.',
        type: AppToastType.error,
      );
    }
  }

  static Color _tileColorFor(String slot) => switch (slot) {
    'Breakfast' => AppColors.yellow,
    'Dinner' => AppColors.peach,
    'Snack' => AppColors.yellow,
    _ => AppColors.softGreen,
  };

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final days = _days;
    final conflicts = _conflicts;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(v(20), v(12), v(20), v(20)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: v(40),
                height: v(4),
                decoration: BoxDecoration(
                  color: AppColors.borderGreen,
                  borderRadius: BorderRadius.circular(v(4)),
                ),
              ),
            ),
            SizedBox(height: v(14)),
            Semantics(
              header: true,
              label:
                  'Add ${widget.recipe.title} to your meal plan. '
                  '${widget.recipe.calories} kilocalories, '
                  '${widget.recipe.proteinGrams} grams protein, '
                  '${widget.recipe.carbsGrams} grams carbs, '
                  '${widget.recipe.fatGrams} grams fat',
              excludeSemantics: true,
              child: _RecipeSummaryCard(recipe: widget.recipe),
            ),
            SizedBox(height: v(16)),
            Row(
              children: [
                Expanded(
                  flex: 9,
                  child: _PlanPicker<String>(
                    label: _slot,
                    semanticsLabel: 'Meal, $_slot',
                    icon: Icons.keyboard_arrow_down_rounded,
                    enabled: !_saving,
                    options: [
                      for (final slot in recipePlanSlots.keys)
                        (value: slot, label: slot),
                    ],
                    selected: _slot,
                    onSelected: (slot) => setState(() => _slot = slot),
                  ),
                ),
                SizedBox(width: v(8)),
                Expanded(
                  flex: 11,
                  child: _PlanPicker<int>(
                    label:
                        '${days[_dayIndex].label} · ${recipePlanSlots[_slot]}',
                    semanticsLabel:
                        'Day, ${days[_dayIndex].label} at '
                        '${recipePlanSlots[_slot]}',
                    icon: Icons.edit_outlined,
                    enabled: !_saving,
                    options: [
                      for (var i = 0; i < days.length; i++)
                        (value: i, label: days[i].label),
                    ],
                    selected: _dayIndex,
                    onSelected: (i) => setState(() => _dayIndex = i),
                  ),
                ),
              ],
            ),
            if (conflicts.isNotEmpty) ...[
              SizedBox(height: v(14)),
              Container(
                padding: EdgeInsets.all(v(12)),
                decoration: BoxDecoration(
                  color: AppColors.peach,
                  borderRadius: BorderRadius.circular(v(18)),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: AppColors.darkGreen,
                      size: v(20),
                    ),
                    SizedBox(width: v(10)),
                    Expanded(
                      child: Text(
                        'Contains ${conflicts.join(', ')}, which you’ve saved '
                        'as an allergy.',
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
            SizedBox(height: v(16)),
            AppActionButton(
              label: _saving ? 'Adding…' : 'Add to Meal Plan',
              icon: Icons.edit_calendar_outlined,
              onPressed: _saving ? null : _add,
            ),
            SizedBox(height: v(10)),
            SizedBox(
              height: v(52),
              child: OutlinedButton(
                onPressed: _saving ? null : () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.darkGreen,
                  side: const BorderSide(color: AppColors.borderGreen),
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  'Cancel – back to recipe',
                  style: TextStyle(
                    fontSize: AppResponsive.font(context, 15),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            SizedBox(height: v(18)),
            Text(
              'After adding, return to recipe or view Meal Plan. Nothing '
              'counts as eaten.',
              style: TextStyle(
                color: AppColors.mutedGreen,
                fontSize: AppResponsive.font(context, 13),
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Photo, title, "25 min · Easy" and macro chips.
class _RecipeSummaryCard extends StatelessWidget {
  const _RecipeSummaryCard({required this.recipe});

  final Recipe recipe;

  String get _meta {
    final time = recipe.totalTime.replaceAll(RegExp(r'\s*total$'), '').trim();
    return [
      time,
      recipe.difficulty.trim(),
    ].where((part) => part.isNotEmpty).join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    Widget fallback() => Container(
      color: AppColors.softGreen,
      alignment: Alignment.center,
      child: Icon(
        Icons.restaurant_rounded,
        color: AppColors.green.withValues(alpha: .6),
        size: v(30),
      ),
    );
    return Container(
      padding: EdgeInsets.all(v(10)),
      decoration: BoxDecoration(
        color: AppColors.surfaceGreen,
        borderRadius: BorderRadius.circular(v(30)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(v(18)),
            child: SizedBox(
              width: v(96),
              height: v(130),
              child: AppNetworkImage(
                url: recipe.imageUrl,
                placeholder: const ColoredBox(color: AppColors.softGreen),
                fallback: fallback(),
              ),
            ),
          ),
          SizedBox(width: v(12)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  recipe.title,
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 16),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: v(6)),
                Text(
                  _meta,
                  style: TextStyle(
                    color: AppColors.mutedGreen,
                    fontSize: AppResponsive.font(context, 13),
                  ),
                ),
                SizedBox(height: v(10)),
                Wrap(
                  spacing: v(4),
                  runSpacing: v(6),
                  children: [
                    _MacroChip('${recipe.calories} kcal', AppColors.softGreen),
                    _MacroChip(
                      '${recipe.proteinGrams} g P',
                      AppColors.softGreen,
                    ),
                    _MacroChip('${recipe.carbsGrams} g C', AppColors.yellow),
                    _MacroChip('${recipe.fatGrams} g F', AppColors.peach),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MacroChip extends StatelessWidget {
  const _MacroChip(this.label, this.color);

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: AppResponsive.value(context, 10),
        vertical: AppResponsive.value(context, 5),
      ),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 20)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: AppColors.darkGreen,
          fontSize: AppResponsive.font(context, 12),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Outline pill that opens a menu of [options].
class _PlanPicker<T> extends StatelessWidget {
  const _PlanPicker({
    required this.label,
    required this.semanticsLabel,
    required this.icon,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.enabled = true,
  });

  final String label;
  final String semanticsLabel;
  final IconData icon;
  final List<({T value, String label})> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticsLabel,
      hint: 'Double tap to change',
      excludeSemantics: true,
      child: PopupMenuButton<T>(
        enabled: enabled,
        initialValue: selected,
        onSelected: onSelected,
        color: AppColors.cream,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(v(18)),
        ),
        itemBuilder: (_) => [
          for (final option in options)
            PopupMenuItem<T>(
              value: option.value,
              child: Text(
                option.label,
                style: TextStyle(
                  color: AppColors.darkGreen,
                  fontSize: AppResponsive.font(context, 15),
                  fontWeight: option.value == selected
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
              ),
            ),
        ],
        child: Container(
          constraints: BoxConstraints(minHeight: v(48)),
          padding: EdgeInsets.symmetric(horizontal: v(14), vertical: v(8)),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(v(30)),
            border: Border.all(color: AppColors.borderGreen),
          ),
          child: Row(
            children: [
              Expanded(
                // Wraps instead of hiding the time on small, large-text
                // screens.
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 14),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              SizedBox(width: v(6)),
              Icon(icon, color: AppColors.darkGreen, size: v(20)),
            ],
          ),
        ),
      ),
    );
  }
}
