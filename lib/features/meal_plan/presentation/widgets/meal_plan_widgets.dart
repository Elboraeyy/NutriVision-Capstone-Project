import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_progress_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../domain/entities/plan_nutrition.dart';
import '../../domain/entities/planned_meal.dart';
import '../../../../core/widgets/app_motion.dart';

// Meal Plan tab sections, matching the Figma "Meal Plan" frame (206:5249) at
// the 390 reference width. See docs/figma/meal_plan/meal-plan/design-notes.md.

/// Left-aligned tab header: "NutriVision", title and subtitle.
class MealPlanTabHeader extends StatelessWidget {
  const MealPlanTabHeader({
    super.key,
    this.title = 'Your week, well planned.',
    this.subtitle = 'A little planning. More room to enjoy.',
  });

  /// Height below the status bar at the 390 reference width (the 207 Figma
  /// header).
  static const double height = 160;

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final radius = Radius.circular(AppResponsive.value(context, 56));

    // Fixed-height header: text scales with the system setting up to 1.15.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Container(
        width: double.infinity,
        height: topInset + AppResponsive.value(context, height),
        padding: EdgeInsets.fromLTRB(
          AppResponsive.value(context, 20),
          topInset + AppResponsive.value(context, 6),
          AppResponsive.value(context, 20),
          AppResponsive.value(context, 26),
        ),
        decoration: BoxDecoration(
          color: AppColors.green,
          borderRadius: BorderRadius.only(
            bottomLeft: radius,
            bottomRight: radius,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'NutriVision',
              style: TextStyle(
                color: Colors.white,
                fontSize: AppResponsive.font(context, 15),
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: AppResponsive.value(context, 14)),
            Expanded(
              child: Align(
                alignment: Alignment.bottomLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomLeft,
                  // The title wraps at the Figma width; the whole block scales
                  // down instead of clipping on small phones or large text.
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: AppResponsive.value(context, 300),
                        ),
                        child: Semantics(
                          header: true,
                          child: Text(
                            title,
                            maxLines: 2,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: AppResponsive.font(context, 30),
                              fontWeight: FontWeight.w800,
                              height: 1.13,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: AppResponsive.value(context, 10)),
                      Text(
                        subtitle,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: AppColors.softGreen,
                          fontSize: AppResponsive.font(context, 14),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Planned nutrition" card: calories against the target, macro tiles with
/// progress bars, and the estimate note. Shared by the meal plan screens.
class PlannedNutritionCard extends StatelessWidget {
  const PlannedNutritionCard({
    super.key,
    required this.nutrition,
    this.title = 'Planned nutrition',
  });

  final PlanNutrition nutrition;

  /// Card title, e.g. "Draft daily totals" on AI Plan Generate.
  final String title;

  @override
  Widget build(BuildContext context) {
    final number = _thousands;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        AppResponsive.value(context, 16),
        AppResponsive.value(context, 13),
        AppResponsive.value(context, 16),
        AppResponsive.value(context, 14),
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceGreen,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            label:
                '$title, ${number(nutrition.calories)} of '
                '${number(nutrition.targetCalories)} kilocalorie target',
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 20),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: AppResponsive.value(context, 8)),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppResponsive.value(context, 8),
                  children: [
                    Text(
                      number(nutrition.calories),
                      style: TextStyle(
                        color: AppColors.darkGreen,
                        fontSize: AppResponsive.font(context, 36),
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                    Text(
                      'kcal / ${number(nutrition.targetCalories)} target',
                      style: TextStyle(
                        color: AppColors.mutedGreen,
                        fontSize: AppResponsive.font(context, 13),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 12)),
          Row(
            children: [
              Expanded(
                child: _MacroProgressTile(
                  label: 'Protein',
                  current: nutrition.proteinGrams,
                  target: nutrition.targetProteinGrams,
                  progress: nutrition.proteinRatio,
                  color: AppColors.softGreen,
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 8)),
              Expanded(
                child: _MacroProgressTile(
                  label: 'Carbs',
                  current: nutrition.carbsGrams,
                  target: nutrition.targetCarbsGrams,
                  progress: nutrition.carbsRatio,
                  color: AppColors.yellow,
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 8)),
              Expanded(
                child: _MacroProgressTile(
                  label: 'Fat',
                  current: nutrition.fatGrams,
                  target: nutrition.targetFatGrams,
                  progress: nutrition.fatRatio,
                  color: AppColors.peach,
                ),
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 14)),
          Text(
            nutrition.note,
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 13),
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

String _thousands(int value) => NumberFormat.decimalPattern().format(value);

class _MacroProgressTile extends StatelessWidget {
  const _MacroProgressTile({
    required this.label,
    required this.current,
    required this.target,
    required this.progress,
    required this.color,
  });

  final String label;
  final int current;
  final int target;
  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label $current of $target grams',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          AppResponsive.value(context, 12),
          AppResponsive.value(context, 7),
          AppResponsive.value(context, 12),
          AppResponsive.value(context, 8),
        ),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(AppResponsive.value(context, 18)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 13),
              ),
            ),
            SizedBox(height: AppResponsive.value(context, 3)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                '$current / $target g',
                maxLines: 1,
                style: TextStyle(
                  color: AppColors.darkGreen,
                  fontSize: AppResponsive.font(context, 14),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            SizedBox(height: AppResponsive.value(context, 6)),
            ClipRRect(
              borderRadius: BorderRadius.circular(
                AppResponsive.value(context, 4),
              ),
              child: AppAnimatedProgress(
                value: progress,
                builder: (context, animated) => LinearProgressIndicator(
                  value: animated,
                  minHeight: AppResponsive.value(context, 4),
                  backgroundColor: Colors.white.withValues(alpha: .6),
                  valueColor: AlwaysStoppedAnimation(
                    AppProgressColors.of(
                      current,
                      target,
                      base: AppColors.darkGreen,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Selected day title with "Copy this day" and "Edit plan", plus the
/// planned/logged summary.
class MealPlanDayHeader extends StatelessWidget {
  const MealPlanDayHeader({
    super.key,
    required this.title,
    required this.summary,
    required this.onEditPlan,
    this.onCopyDay,
  });

  final String title;
  final String summary;
  final VoidCallback onEditPlan;

  /// Hidden when null (a day with nothing planned).
  final VoidCallback? onCopyDay;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 20),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            if (onCopyDay != null)
              IconButton(
                onPressed: onCopyDay,
                tooltip: 'Copy this day',
                color: AppColors.darkGreen,
                constraints: BoxConstraints.tight(
                  Size.square(AppResponsive.value(context, 44)),
                ),
                icon: Icon(
                  Icons.content_copy_rounded,
                  size: AppResponsive.value(context, 20),
                ),
              ),
            TextButton(
              onPressed: onEditPlan,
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
                  Text(
                    'Edit plan',
                    style: TextStyle(
                      fontSize: AppResponsive.font(context, 15),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(width: AppResponsive.value(context, 6)),
                  Icon(
                    Icons.arrow_outward_rounded,
                    size: AppResponsive.value(context, 18),
                  ),
                ],
              ),
            ),
          ],
        ),
        Text(
          summary,
          style: TextStyle(
            color: AppColors.mutedGreen,
            fontSize: AppResponsive.font(context, 13),
          ),
        ),
      ],
    );
  }
}

/// The colour of every planned meal card (owner request, 2026-12-03: one
/// colour instead of a colour per row). An eaten meal turns dark green.
const Color plannedMealCardColor = AppColors.surfaceGreen;

/// Compact planned meal row: photo, slot · time, name, estimated calories,
/// and a check action that toggles the meal between eaten and not eaten.
class PlannedMealRow extends StatelessWidget {
  const PlannedMealRow({
    super.key,
    required this.meal,
    required this.color,
    required this.onTap,
    this.onLogMeal,
  });

  final PlannedMeal meal;
  final Color color;
  final VoidCallback onTap;

  /// Toggles the meal in the diary (log, or remove the log when already
  /// logged); null hides or disables the action.
  final VoidCallback? onLogMeal;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppResponsive.value(context, 28));
    final slot = [
      meal.type,
      meal.time,
      if (meal.servings != 1) meal.servingsLabel,
    ].join(' · ');
    // An eaten meal turns dark green, like a chosen goal in onboarding.
    final eaten = meal.isLogged;
    final titleColor = eaten ? AppColors.cream : AppColors.darkGreen;
    return Material(
      color: eaten ? AppColors.green : color,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(AppResponsive.value(context, 10)),
          child: Row(
            children: [
              _PlannedMealPhoto(imageUrl: meal.imageUrl),
              SizedBox(width: AppResponsive.value(context, 14)),
              Expanded(
                child: Semantics(
                  button: true,
                  label:
                      '$slot, ${meal.title}, estimated ${meal.calories} '
                      'kilocalories${meal.isLogged ? ', logged' : ''}. '
                      'Open meal details',
                  excludeSemantics: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        slot,
                        style: TextStyle(
                          color: eaten
                              ? AppColors.cream.withValues(alpha: .78)
                              : AppColors.mutedGreen,
                          fontSize: AppResponsive.font(context, 13),
                        ),
                      ),
                      SizedBox(height: AppResponsive.value(context, 4)),
                      Text(
                        meal.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: titleColor,
                          fontSize: AppResponsive.font(context, 16),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: AppResponsive.value(context, 4)),
                      Text(
                        'Est. ${meal.calories} kcal',
                        style: TextStyle(
                          color: titleColor,
                          fontSize: AppResponsive.font(context, 14),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 8)),
              _MealCheckButton(
                mealTitle: meal.title,
                isLogged: meal.isLogged,
                onDark: eaten,
                onPressed: onLogMeal,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlannedMealPhoto extends StatelessWidget {
  const _PlannedMealPhoto({required this.imageUrl, this.size = 68});

  /// Image URL from the meal data; an icon is shown when it is empty or fails.
  final String imageUrl;

  /// Side length at the 390 reference width.
  final double size;

  @override
  Widget build(BuildContext context) {
    final size = AppResponsive.value(context, this.size);
    Widget fallback() => Container(
      width: size,
      height: size,
      color: Colors.white.withValues(alpha: .55),
      child: Icon(
        Icons.restaurant_rounded,
        color: AppColors.green,
        size: AppResponsive.value(context, 28),
      ),
    );
    final Widget image;
    if (imageUrl.startsWith('http')) {
      image = Image.network(
        imageUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback(),
      );
    } else if (imageUrl.isNotEmpty) {
      image = Image.asset(
        imageUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback(),
      );
    } else {
      image = fallback();
    }
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 20)),
        child: image,
      ),
    );
  }
}

/// "Mark as eaten" check toggle for a planned meal, drawn like the goal
/// choice in onboarding: an empty circle until the meal is eaten, then a
/// ringed check (lime on the dark eaten row, green on a light card). Tapping
/// it again removes the log.
class _MealCheckButton extends StatelessWidget {
  const _MealCheckButton({
    required this.mealTitle,
    required this.isLogged,
    required this.onPressed,
    this.onDark = false,
  });

  final String mealTitle;
  final bool isLogged;

  /// The button sits on a dark (eaten) background.
  final bool onDark;

  /// Logs or unlogs the meal; null disables the action (for example while
  /// saving).
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final size = AppResponsive.value(context, 30);
    final enabled = onPressed != null;
    final checkColor = onDark ? AppColors.lime : AppColors.green;
    final circle = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isLogged
            ? Colors.transparent
            : Colors.white.withValues(alpha: enabled ? .7 : .4),
        border: Border.all(
          color: isLogged
              ? checkColor
              : AppColors.borderGreen.withValues(alpha: enabled ? 1 : .5),
          width: 2,
        ),
      ),
      child: isLogged
          ? Icon(
              Icons.check_rounded,
              size: AppResponsive.value(context, 18),
              color: checkColor,
            )
          : null,
    );
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      checked: isLogged,
      label: isLogged
          ? '$mealTitle logged as eaten'
          : 'Mark $mealTitle as eaten',
      hint: isLogged ? 'Tap to mark as not eaten' : null,
      onTap: enabled ? onPressed : null,
      excludeSemantics: true,
      child: Tooltip(
        message: isLogged ? 'Unmark' : 'Mark as eaten',
        child: SizedBox(
          width: 48,
          height: 48,
          child: Material(
            type: MaterialType.transparency,
            child: InkResponse(
              onTap: enabled ? onPressed : null,
              radius: 26,
              child: Center(child: circle),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown when the selected day has no planned meals.
class MealPlanEmptyDay extends StatelessWidget {
  const MealPlanEmptyDay({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(AppResponsive.value(context, 20)),
      decoration: BoxDecoration(
        color: AppColors.surfaceGreen,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 28)),
      ),
      child: Column(
        children: [
          Icon(
            Icons.restaurant_menu_rounded,
            color: AppColors.green,
            size: AppResponsive.value(context, 30),
          ),
          SizedBox(height: AppResponsive.value(context, 8)),
          Text(
            'No meals planned for this day',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 16),
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 4)),
          Text(
            'Use Generate plan to build one around your goals.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 13),
            ),
          ),
        ],
      ),
    );
  }
}

/// Planned meal card, matching the Figma "Edit Meal Plan" meal cards: photo,
/// slot · time, name, estimated calories, macro line, allergen line, and the
/// "Generate new meal" / "Replace meal from Discover" actions when
/// [showActions] is set. Without actions it can show the eaten check action.
class PlannedMealCard extends StatelessWidget {
  const PlannedMealCard({
    super.key,
    required this.meal,
    this.color,
    this.onTap,
    this.onCycleAlternative,
    this.onReplaceFromDiscover,
    this.onLogMeal,
    this.isCycling = false,
    this.actionsEnabled = true,
    this.showActions = false,
    this.replaceLabel = 'Replace meal from Discover',
    this.tapLabel,
  });

  final PlannedMeal meal;

  /// Card colour; defaults to the meal's own tile colour.
  final Color? color;
  final VoidCallback? onTap;
  final VoidCallback? onCycleAlternative;
  final VoidCallback? onReplaceFromDiscover;
  final VoidCallback? onLogMeal;

  /// This card's meal is being regenerated.
  final bool isCycling;

  /// False disables the card actions, e.g. while another meal regenerates.
  final bool actionsEnabled;
  final bool showActions;
  final String replaceLabel;

  /// Spoken after the card content when [onTap] is set, e.g. "Open recipe".
  final String? tapLabel;

  /// "Contains: Dairy" → "Allergens: Dairy"; null when none are declared.
  String? get _allergenLine {
    final text = meal.allergens.trim();
    if (text.isEmpty || text.toLowerCase().startsWith('no ')) return null;
    const prefix = 'contains:';
    final body = text.toLowerCase().startsWith(prefix)
        ? text.substring(prefix.length).trim()
        : text;
    return 'Allergens: $body';
  }

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final radius = BorderRadius.circular(v(30));
    final slot = [
      meal.type,
      meal.time,
      if (meal.servings != 1) meal.servingsLabel,
    ].join(' · ');
    final macros =
        '${meal.proteinGrams} g protein · ${meal.carbsGrams} g carbs · '
        '${meal.fatGrams} g fat';
    final allergens = _allergenLine;

    return AppPressable(
      scale: .98,
      child: Material(
        color: color ?? Color(meal.tileColorHex),
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.fromLTRB(v(14), v(14), v(14), v(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  button: onTap != null,
                  label:
                      '$slot, ${meal.title}, estimated ${meal.calories} '
                      'kilocalories. $macros.'
                      '${allergens == null ? '' : ' $allergens.'}'
                      '${meal.isAiGenerated ? ' Recipe written by AI, values are estimates.' : ''}'
                      '${meal.isLogged ? ' Logged.' : ''}'
                      '${onTap != null && tapLabel != null ? ' $tapLabel.' : ''}',
                  excludeSemantics: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _PlannedMealPhoto(imageUrl: meal.imageUrl, size: 88),
                          SizedBox(width: v(14)),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  slot,
                                  style: TextStyle(
                                    color: AppColors.mutedGreen,
                                    fontSize: AppResponsive.font(context, 13),
                                  ),
                                ),
                                SizedBox(height: v(4)),
                                Text(
                                  meal.title,
                                  style: TextStyle(
                                    color: AppColors.darkGreen,
                                    fontSize: AppResponsive.font(context, 16),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                if (meal.isAiGenerated) ...[
                                  SizedBox(height: v(6)),
                                  const _AiRecipeChip(),
                                ],
                                SizedBox(height: v(4)),
                                Text(
                                  'Est. ${meal.calories} kcal',
                                  style: TextStyle(
                                    color: AppColors.darkGreen,
                                    fontSize: AppResponsive.font(context, 14),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!showActions) ...[
                            SizedBox(width: v(8)),
                            if (meal.isLogged || onLogMeal != null)
                              _MealCheckButton(
                                mealTitle: meal.title,
                                isLogged: meal.isLogged,
                                onPressed: onLogMeal,
                              ),
                          ],
                        ],
                      ),
                      SizedBox(height: v(12)),
                      Text(
                        macros,
                        style: TextStyle(
                          color: AppColors.darkGreen,
                          fontSize: AppResponsive.font(context, 14),
                        ),
                      ),
                      if (allergens != null) ...[
                        SizedBox(height: v(12)),
                        Text(
                          allergens,
                          style: TextStyle(
                            color: AppColors.darkGreen,
                            fontSize: AppResponsive.font(context, 13),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (showActions) ...[
                  SizedBox(height: v(14)),
                  _CardActionButton(
                    label: isCycling ? 'Generating…' : 'Generate new meal',
                    semanticsLabel:
                        'Generate a new meal instead of ${meal.title}',
                    icon: Icons.sync_rounded,
                    busy: isCycling,
                    onPressed: actionsEnabled && !isCycling
                        ? onCycleAlternative
                        : null,
                  ),
                  SizedBox(height: v(12)),
                  _CardActionButton(
                    label: replaceLabel,
                    semanticsLabel:
                        'Replace ${meal.title} with a Discover recipe',
                    icon: Icons.arrow_outward_rounded,
                    onPressed: actionsEnabled && !isCycling
                        ? onReplaceFromDiscover
                        : null,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CardActionButton extends StatelessWidget {
  const _CardActionButton({
    required this.label,
    required this.semanticsLabel,
    required this.icon,
    required this.onPressed,
    this.busy = false,
  });

  final String label;
  final String semanticsLabel;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final iconSize = AppResponsive.value(context, 18);
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: semanticsLabel,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: AppResponsive.value(context, 40),
        ),
        child: OutlinedButton.icon(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.darkGreen,
            disabledForegroundColor: AppColors.darkGreen.withValues(alpha: .45),
            side: const BorderSide(color: AppColors.borderGreen),
            shape: const StadiumBorder(),
            // The visible 40 high pill is the tap target; no extra margin.
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: EdgeInsets.symmetric(
              horizontal: AppResponsive.value(context, 12),
            ),
          ),
          icon: busy
              ? SizedBox(
                  width: iconSize,
                  height: iconSize,
                  child: const CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.green,
                  ),
                )
              : Icon(icon, size: iconSize),
          label: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: AppResponsive.font(context, 14),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the NutriVision-styled calendar for meal plan dates and resolves to
/// the picked day (time stripped), or null when dismissed. The range covers
/// one year back and one year ahead of today.
Future<DateTime?> showMealPlanDatePicker(
  BuildContext context, {
  required DateTime initialDate,
  String helpText = 'Choose a day',
  DateTime? firstDate,
}) async {
  final today = DateUtils.dateOnly(DateTime.now());
  final first = firstDate ?? DateTime(today.year - 1, today.month, today.day);
  final last = DateTime(today.year + 1, today.month, today.day);
  var initial = DateUtils.dateOnly(initialDate);
  if (initial.isBefore(first)) initial = first;
  if (initial.isAfter(last)) initial = last;
  final picked = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: first,
    lastDate: last,
    helpText: helpText,
    builder: (context, child) {
      final theme = Theme.of(context);
      return Theme(
        data: theme.copyWith(
          colorScheme: theme.colorScheme.copyWith(
            primary: AppColors.green,
            onPrimary: AppColors.cream,
            surface: AppColors.cream,
            onSurface: AppColors.darkGreen,
          ),
          datePickerTheme: DatePickerThemeData(
            backgroundColor: AppColors.cream,
            headerBackgroundColor: AppColors.darkGreen,
            headerForegroundColor: AppColors.cream,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
          ),
        ),
        child: child!,
      );
    },
  );
  return picked == null ? null : DateUtils.dateOnly(picked);
}

/// Asks where to copy a planned day: tomorrow, the next 3 days, or the next
/// 7 days. Resolves to the number of days, or null when dismissed.
Future<int?> showCopyPlanDaySheet(BuildContext context) {
  return showModalBottomSheet<int>(
    context: context,
    backgroundColor: AppColors.cream,
    showDragHandle: true,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppResponsive.value(context, 28)),
      ),
    ),
    builder: (sheetContext) {
      double v(double base) => AppResponsive.value(sheetContext, base);
      Widget option(String label, int days) => ListTile(
        title: Text(
          label,
          style: TextStyle(
            color: AppColors.darkGreen,
            fontSize: AppResponsive.font(sheetContext, 16),
            fontWeight: FontWeight.w700,
          ),
        ),
        trailing: const Icon(
          Icons.arrow_forward_rounded,
          color: AppColors.darkGreen,
        ),
        minTileHeight: v(52),
        onTap: () => Navigator.of(sheetContext).pop(days),
      );
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(v(8), 0, v(8), v(12)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: v(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        'Copy this day',
                        style: TextStyle(
                          color: AppColors.darkGreen,
                          fontSize: AppResponsive.font(sheetContext, 20),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    SizedBox(height: v(4)),
                    Text(
                      'Replaces what’s planned on those days. Eaten checks '
                      'are not copied.',
                      style: TextStyle(
                        color: AppColors.mutedGreen,
                        fontSize: AppResponsive.font(sheetContext, 13),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: v(8)),
              option('Tomorrow', 1),
              option('Next 3 days', 3),
              option('Next 7 days', 7),
            ],
          ),
        ),
      );
    },
  );
}

/// Marks a planned meal whose recipe the AI wrote (owner request,
/// 2026-12-04); its values are estimates.
class _AiRecipeChip extends StatelessWidget {
  const _AiRecipeChip();

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: v(8), vertical: v(3)),
      decoration: BoxDecoration(
        color: AppColors.green,
        borderRadius: BorderRadius.circular(v(20)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.auto_awesome_rounded, size: v(13), color: AppColors.lime),
          SizedBox(width: v(4)),
          Text(
            'AI recipe',
            style: TextStyle(
              color: AppColors.lime,
              fontSize: AppResponsive.font(context, 11),
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
