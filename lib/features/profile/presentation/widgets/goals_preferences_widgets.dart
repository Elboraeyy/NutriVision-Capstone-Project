import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';

/// Green rounded header with a back link to Profile & Settings (Figma 185:5174).
class GoalsDietaryHeader extends StatelessWidget {
  const GoalsDietaryHeader({super.key, required this.onBack});

  static const double baseHeight = 128;
  static const double overlapDepth = 36;

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;

    return Container(
      height: topInset + AppResponsive.value(context, baseHeight),
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        AppResponsive.value(context, 16),
        topInset + AppResponsive.value(context, 4),
        AppResponsive.value(context, 22),
        AppResponsive.value(context, 10),
      ),
      decoration: BoxDecoration(
        color: AppColors.green,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(AppResponsive.value(context, 38)),
          bottomRight: Radius.circular(AppResponsive.value(context, 38)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onBack,
              borderRadius: BorderRadius.circular(24),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: AppResponsive.value(context, 6),
                  vertical: AppResponsive.value(context, 4),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                      size: AppResponsive.value(context, 18),
                    ),
                    SizedBox(width: AppResponsive.value(context, 6)),
                    Text(
                      'Profile & Settings',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: AppResponsive.font(context, 12.5),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 4)),
          Align(
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  'Goals & dietary\npreferences.',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: AppResponsive.font(context, 23),
                    fontWeight: FontWeight.w800,
                    height: 1.06,
                  ),
                ),
                SizedBox(height: AppResponsive.value(context, 4)),
                Text(
                  'Shape your targets and food choices.',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.softGreen,
                    fontSize: AppResponsive.font(context, 11.5),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared card surface matching the NutriVision light-green rounded cards.
class GoalsSectionCard extends StatelessWidget {
  const GoalsSectionCard({
    super.key,
    required this.child,
    this.backgroundColor,
  });

  final Widget child;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(AppResponsive.value(context, 18)),
      decoration: BoxDecoration(
        color: backgroundColor ?? AppColors.softGreen.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 24)),
        border: Border.all(
          color: AppColors.borderGreen.withValues(alpha: 0.32),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkGreen.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Dark green rounded chip with a lime checkmark matching the Figma design.
class PreferencesSelectionChip extends StatelessWidget {
  const PreferencesSelectionChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: AppResponsive.value(context, 13),
        vertical: AppResponsive.value(context, 8),
      ),
      decoration: BoxDecoration(
        color: AppColors.green,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.check_rounded,
            color: AppColors.lime,
            size: AppResponsive.value(context, 14),
          ),
          SizedBox(width: AppResponsive.value(context, 5)),
          Text(
            label,
            style: TextStyle(
              color: Colors.white,
              fontSize: AppResponsive.font(context, 12),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Card displaying the user's primary nutrition goal and body metrics shortcut.
class YourGoalCard extends StatelessWidget {
  const YourGoalCard({
    super.key,
    required this.goal,
    required this.metricsSummary,
    required this.onEditGoal,
    required this.onEditMetrics,
  });

  final String goal;
  final String metricsSummary;
  final VoidCallback onEditGoal;
  final VoidCallback onEditMetrics;

  @override
  Widget build(BuildContext context) {
    return GoalsSectionCard(
      backgroundColor: AppColors.softGreen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Your goal',
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 16),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              InkWell(
                onTap: onEditMetrics,
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: AppResponsive.value(context, 8),
                    vertical: AppResponsive.value(context, 4),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.straighten_rounded,
                        size: AppResponsive.value(context, 14),
                        color: AppColors.green,
                      ),
                      SizedBox(width: AppResponsive.value(context, 4)),
                      Text(
                        'Body metrics',
                        style: TextStyle(
                          color: AppColors.green,
                          fontSize: AppResponsive.font(context, 11.5),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 10)),
          InkWell(
            onTap: onEditGoal,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: EdgeInsets.symmetric(
                vertical: AppResponsive.value(context, 4),
              ),
              child: Row(
                children: [
                  Container(
                    width: AppResponsive.value(context, 38),
                    height: AppResponsive.value(context, 38),
                    decoration: const BoxDecoration(
                      color: AppColors.green,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.track_changes_rounded,
                      color: Colors.white,
                      size: AppResponsive.value(context, 20),
                    ),
                  ),
                  SizedBox(width: AppResponsive.value(context, 12)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          goal,
                          style: TextStyle(
                            color: AppColors.darkGreen,
                            fontSize: AppResponsive.font(context, 14),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: AppResponsive.value(context, 2)),
                        Text(
                          metricsSummary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.mutedGreen,
                            fontSize: AppResponsive.font(context, 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.edit_outlined,
                    color: AppColors.darkGreen,
                    size: AppResponsive.value(context, 18),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Card displaying selected allergies, safety disclaimer, and Edit allergies button.
class AllergiesCard extends StatelessWidget {
  const AllergiesCard({
    super.key,
    required this.allergies,
    required this.onEditAllergies,
  });

  final List<String> allergies;
  final VoidCallback onEditAllergies;

  @override
  Widget build(BuildContext context) {
    return GoalsSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Allergies',
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 16),
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 10)),
          if (allergies.isEmpty)
            Text(
              'No allergies selected',
              style: TextStyle(
                color: AppColors.mutedGreen,
                fontSize: AppResponsive.font(context, 12),
              ),
            )
          else
            Wrap(
              spacing: AppResponsive.value(context, 8),
              runSpacing: AppResponsive.value(context, 8),
              children: allergies
                  .map((item) => PreferencesSelectionChip(label: item))
                  .toList(),
            ),
          SizedBox(height: AppResponsive.value(context, 12)),
          Text(
            'Always check ingredient lists and food labels for cross-contact risk. AI suggestions may miss trace ingredients.',
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 12),
              height: 1.35,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 14)),
          SizedBox(
            width: double.infinity,
            height: AppResponsive.value(context, 46),
            child: OutlinedButton(
              onPressed: onEditAllergies,
              style: OutlinedButton.styleFrom(
                backgroundColor: AppColors.cream,
                foregroundColor: AppColors.darkGreen,
                side: const BorderSide(color: AppColors.borderGreen),
                shape: const StadiumBorder(),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Edit allergies',
                    style: TextStyle(
                      fontSize: AppResponsive.font(context, 13),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(width: AppResponsive.value(context, 4)),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: AppResponsive.value(context, 18),
                    color: AppColors.darkGreen,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Card displaying the 5 editable colored target pills (Calories, Protein, Carbs, Fat, Water).
class YourDailyTargetsCard extends StatelessWidget {
  const YourDailyTargetsCard({
    super.key,
    required this.calories,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    required this.waterMl,
    required this.isCustom,
    required this.onEditField,
    required this.onResetAuto,
  });

  final int calories;
  final int proteinGrams;
  final int carbsGrams;
  final int fatGrams;
  final int waterMl;
  final bool isCustom;
  final void Function(String fieldKey, String label, String unit, int current)
  onEditField;
  final VoidCallback onResetAuto;

  @override
  Widget build(BuildContext context) {
    return GoalsSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Your daily targets',
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 16),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (isCustom)
                TextButton(
                  onPressed: onResetAuto,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: AppColors.green,
                  ),
                  child: const Text(
                    'Reset auto',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 4)),
          Text(
            'These targets shape future meal plans and AI recommendations. Editing and saving here updates your daily dashboard once saved.',
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 11.5),
              height: 1.35,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 14)),
          _TargetPillRow(
            label: 'Calories',
            value: calories,
            unit: 'kcal',
            fillColor: AppColors.cream,
            onTap: () => onEditField('calories', 'Calories', 'kcal', calories),
          ),
          SizedBox(height: AppResponsive.value(context, 10)),
          _TargetPillRow(
            label: 'Protein',
            value: proteinGrams,
            unit: 'g',
            fillColor: AppColors.softGreen,
            onTap: () => onEditField('protein', 'Protein', 'g', proteinGrams),
          ),
          SizedBox(height: AppResponsive.value(context, 10)),
          _TargetPillRow(
            label: 'Carbohydrates',
            value: carbsGrams,
            unit: 'g',
            fillColor: AppColors.yellow,
            onTap: () => onEditField('carbs', 'Carbohydrates', 'g', carbsGrams),
          ),
          SizedBox(height: AppResponsive.value(context, 10)),
          _TargetPillRow(
            label: 'Fat',
            value: fatGrams,
            unit: 'g',
            fillColor: AppColors.peach,
            onTap: () => onEditField('fat', 'Fat', 'g', fatGrams),
          ),
          SizedBox(height: AppResponsive.value(context, 10)),
          _TargetPillRow(
            label: 'Water',
            value: waterMl,
            unit: 'ml',
            fillColor: AppColors.cream,
            onTap: () => onEditField('water', 'Water', 'ml', waterMl),
          ),
        ],
      ),
    );
  }
}

class _TargetPillRow extends StatelessWidget {
  const _TargetPillRow({
    required this.label,
    required this.value,
    required this.unit,
    required this.fillColor,
    required this.onTap,
  });

  final String label;
  final int value;
  final String unit;
  final Color fillColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 13.5),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Semantics(
          button: true,
          label: 'Edit $label target',
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(24),
              child: Ink(
                width: AppResponsive.value(context, 148),
                padding: EdgeInsets.symmetric(
                  horizontal: AppResponsive.value(context, 14),
                  vertical: AppResponsive.value(context, 10),
                ),
                decoration: BoxDecoration(
                  color: fillColor,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: AppColors.borderGreen.withValues(alpha: 0.7),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _formatTargetNumber(value),
                        style: TextStyle(
                          color: AppColors.darkGreen,
                          fontSize: AppResponsive.font(context, 13),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      unit,
                      style: TextStyle(
                        color: AppColors.mutedGreen,
                        fontSize: AppResponsive.font(context, 12),
                      ),
                    ),
                    SizedBox(width: AppResponsive.value(context, 8)),
                    Icon(
                      Icons.edit_outlined,
                      size: AppResponsive.value(context, 15),
                      color: AppColors.darkGreen,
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

String _formatTargetNumber(int value) {
  final str = value.toString();
  if (str.length <= 3) return str;
  final buffer = StringBuffer();
  for (var i = 0; i < str.length; i++) {
    final reverseIndex = str.length - i;
    buffer.write(str[i]);
    if (reverseIndex > 1 && reverseIndex % 3 == 1) {
      buffer.write(',');
    }
  }
  return buffer.toString();
}

/// Card for selecting the dietary pattern with an inline popup dropdown.
class DietaryPatternCard extends StatelessWidget {
  const DietaryPatternCard({
    super.key,
    required this.selectedPattern,
    required this.patterns,
    required this.onPatternChanged,
  });

  final String selectedPattern;
  final List<String> patterns;
  final ValueChanged<String> onPatternChanged;

  @override
  Widget build(BuildContext context) {
    return GoalsSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Dietary pattern',
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 16),
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 12)),
          PopupMenuButton<String>(
            onSelected: onPatternChanged,
            color: AppColors.cream,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            itemBuilder: (context) => patterns
                .map(
                  (pattern) => PopupMenuItem<String>(
                    value: pattern,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            pattern,
                            style: TextStyle(
                              color: AppColors.darkGreen,
                              fontSize: AppResponsive.font(context, 13),
                              fontWeight: pattern == selectedPattern
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                        if (pattern == selectedPattern)
                          Icon(
                            Icons.check_rounded,
                            color: AppColors.green,
                            size: AppResponsive.value(context, 16),
                          ),
                      ],
                    ),
                  ),
                )
                .toList(),
            child: Padding(
              padding: EdgeInsets.symmetric(
                vertical: AppResponsive.value(context, 4),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          selectedPattern,
                          style: TextStyle(
                            color: AppColors.darkGreen,
                            fontSize: AppResponsive.font(context, 14),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: AppResponsive.value(context, 2)),
                        Text(
                          'Saved from onboarding · Tap to change',
                          style: TextStyle(
                            color: AppColors.mutedGreen,
                            fontSize: AppResponsive.font(context, 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: AppColors.darkGreen,
                    size: AppResponsive.value(context, 22),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Card displaying excluded ingredients and foods you like with edit triggers.
class FoodPreferencesCard extends StatelessWidget {
  const FoodPreferencesCard({
    super.key,
    required this.excludedIngredients,
    required this.likedFoods,
    required this.onEditExcluded,
    required this.onEditLiked,
  });

  final List<String> excludedIngredients;
  final List<String> likedFoods;
  final VoidCallback onEditExcluded;
  final VoidCallback onEditLiked;

  @override
  Widget build(BuildContext context) {
    return GoalsSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Food preferences',
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 16),
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 12)),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Excluded ingredients',
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 13),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                onPressed: onEditExcluded,
                icon: Icon(
                  Icons.edit_outlined,
                  color: AppColors.darkGreen,
                  size: AppResponsive.value(context, 18),
                ),
                visualDensity: VisualDensity.compact,
                tooltip: 'Edit excluded ingredients',
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 6)),
          if (excludedIngredients.isEmpty)
            Text(
              'No excluded ingredients',
              style: TextStyle(
                color: AppColors.mutedGreen,
                fontSize: AppResponsive.font(context, 12),
              ),
            )
          else
            Wrap(
              spacing: AppResponsive.value(context, 8),
              runSpacing: AppResponsive.value(context, 8),
              children: excludedIngredients
                  .map((item) => PreferencesSelectionChip(label: item))
                  .toList(),
            ),
          Padding(
            padding: EdgeInsets.symmetric(
              vertical: AppResponsive.value(context, 14),
            ),
            child: Divider(
              height: 1,
              color: AppColors.borderGreen.withValues(alpha: 0.45),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Foods you like',
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 13),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                onPressed: onEditLiked,
                icon: Icon(
                  Icons.edit_outlined,
                  color: AppColors.darkGreen,
                  size: AppResponsive.value(context, 18),
                ),
                visualDensity: VisualDensity.compact,
                tooltip: 'Edit foods you like',
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 6)),
          if (likedFoods.isEmpty)
            Text(
              'Tap edit to add favorite foods',
              style: TextStyle(
                color: AppColors.mutedGreen,
                fontSize: AppResponsive.font(context, 12),
              ),
            )
          else
            Wrap(
              spacing: AppResponsive.value(context, 8),
              runSpacing: AppResponsive.value(context, 8),
              children: likedFoods
                  .map((item) => PreferencesSelectionChip(label: item))
                  .toList(),
            ),
          SizedBox(height: AppResponsive.value(context, 12)),
          Text(
            'Preferences guide Discover filters and AI suggestions. They are separate from — and cannot override — your allergy restriction.',
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 11.5),
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows a dialog to pick the primary nutrition goal.
Future<String?> showGoalSelectionDialog(
  BuildContext context, {
  required String currentGoal,
  required List<String> options,
}) {
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.cream,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(
        'Choose your primary goal',
        style: TextStyle(
          color: AppColors.darkGreen,
          fontSize: AppResponsive.font(context, 17),
          fontWeight: FontWeight.w800,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: options.map((goal) {
          final selected = goal.toLowerCase() == currentGoal.toLowerCase();
          return ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              goal,
              style: TextStyle(
                color: AppColors.darkGreen,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                fontSize: AppResponsive.font(context, 14),
              ),
            ),
            trailing: selected
                ? const Icon(Icons.check_circle_rounded, color: AppColors.green)
                : const Icon(
                    Icons.circle_outlined,
                    color: AppColors.borderGreen,
                  ),
            onTap: () => Navigator.of(dialogContext).pop(goal),
          );
        }).toList(),
      ),
    ),
  );
}

/// Shows a numeric dialog for editing one daily nutrition target.
Future<int?> showDailyTargetEditDialog(
  BuildContext context, {
  required String label,
  required String unit,
  required int initialValue,
  required int minValue,
  required int maxValue,
}) {
  final controller = TextEditingController(text: '$initialValue');
  String? errorText;

  return showDialog<int>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) {
        return AlertDialog(
          backgroundColor: AppColors.cream,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            'Edit $label',
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 16),
              fontWeight: FontWeight.w800,
            ),
          ),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: 'Daily $label ($unit)',
              errorText: errorText,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.borderGreen),
              ),
            ),
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text(
                'Cancel',
                style: TextStyle(color: AppColors.mutedGreen),
              ),
            ),
            FilledButton(
              onPressed: () {
                final parsed = int.tryParse(controller.text.trim());
                if (parsed == null || parsed < minValue || parsed > maxValue) {
                  setState(() {
                    errorText = 'Enter between $minValue and $maxValue $unit.';
                  });
                  return;
                }
                Navigator.of(dialogContext).pop(parsed);
              },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.green,
                foregroundColor: Colors.white,
              ),
              child: const Text('Apply'),
            ),
          ],
        );
      },
    ),
  );
}

/// Multi-select chip picker dialog with optional allergy conflict blocking.
Future<List<String>?> showMultiSelectChipDialog(
  BuildContext context, {
  required String title,
  required String subtitle,
  required List<String> suggestions,
  required List<String> initialSelected,
  required String customHint,
  List<String> blockedItems = const [],
}) {
  return showDialog<List<String>>(
    context: context,
    builder: (dialogContext) => _MultiSelectChipDialog(
      title: title,
      subtitle: subtitle,
      suggestions: suggestions,
      initialSelected: initialSelected,
      customHint: customHint,
      blockedItems: blockedItems,
    ),
  );
}

class _MultiSelectChipDialog extends StatefulWidget {
  const _MultiSelectChipDialog({
    required this.title,
    required this.subtitle,
    required this.suggestions,
    required this.initialSelected,
    required this.customHint,
    required this.blockedItems,
  });

  final String title;
  final String subtitle;
  final List<String> suggestions;
  final List<String> initialSelected;
  final String customHint;
  final List<String> blockedItems;

  @override
  State<_MultiSelectChipDialog> createState() => _MultiSelectChipDialogState();
}

class _MultiSelectChipDialogState extends State<_MultiSelectChipDialog> {
  late final List<String> _options;
  late final List<String> _selected;
  final TextEditingController _customController = TextEditingController();
  String? _warningText;

  @override
  void initState() {
    super.initState();
    _selected = [...widget.initialSelected];
    _options = [...widget.suggestions];
    for (final item in _selected) {
      if (!_options.any((opt) => opt.toLowerCase() == item.toLowerCase())) {
        _options.add(item);
      }
    }
  }

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  bool _isBlocked(String candidate) {
    final normalized = candidate.trim().toLowerCase();
    return widget.blockedItems.any(
      (b) =>
          b.toLowerCase() == normalized || normalized.contains(b.toLowerCase()),
    );
  }

  void _toggle(String option) {
    if (_isBlocked(option)) {
      setState(() {
        _warningText =
            '$option conflicts with your allergy restrictions and cannot be selected.';
      });
      return;
    }
    setState(() {
      _warningText = null;
      final index = _selected.indexWhere(
        (item) => item.toLowerCase() == option.toLowerCase(),
      );
      if (index >= 0) {
        _selected.removeAt(index);
      } else {
        _selected.add(option);
      }
    });
  }

  void _addCustom() {
    final raw = _customController.text.trim();
    if (raw.isEmpty) return;
    if (_isBlocked(raw)) {
      setState(() {
        _warningText =
            '$raw conflicts with your allergy restrictions and cannot be added.';
      });
      return;
    }
    setState(() {
      if (!_options.any((opt) => opt.toLowerCase() == raw.toLowerCase())) {
        _options.add(raw);
      }
      if (!_selected.any((s) => s.toLowerCase() == raw.toLowerCase())) {
        _selected.add(raw);
      }
      _warningText = null;
      _customController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.cream,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(
        widget.title,
        style: TextStyle(
          color: AppColors.darkGreen,
          fontSize: AppResponsive.font(context, 16),
          fontWeight: FontWeight.w800,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.subtitle,
              style: TextStyle(
                color: AppColors.mutedGreen,
                fontSize: AppResponsive.font(context, 12),
              ),
            ),
            SizedBox(height: AppResponsive.value(context, 12)),
            Wrap(
              spacing: AppResponsive.value(context, 8),
              runSpacing: AppResponsive.value(context, 8),
              children: _options.map((option) {
                final isSelected = _selected.any(
                  (s) => s.toLowerCase() == option.toLowerCase(),
                );
                return FilterChip(
                  label: Text(option),
                  selected: isSelected,
                  onSelected: (_) => _toggle(option),
                  selectedColor: AppColors.green,
                  checkmarkColor: AppColors.lime,
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : AppColors.darkGreen,
                    fontWeight: FontWeight.w600,
                    fontSize: AppResponsive.font(context, 12),
                  ),
                  backgroundColor: AppColors.softGreen.withValues(alpha: 0.55),
                  shape: const StadiumBorder(
                    side: BorderSide(color: AppColors.borderGreen, width: 0.7),
                  ),
                );
              }).toList(),
            ),
            SizedBox(height: AppResponsive.value(context, 12)),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _customController,
                    decoration: InputDecoration(
                      hintText: widget.customHint,
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(
                          color: AppColors.borderGreen,
                        ),
                      ),
                    ),
                    onSubmitted: (_) => _addCustom(),
                  ),
                ),
                SizedBox(width: AppResponsive.value(context, 8)),
                IconButton(
                  onPressed: _addCustom,
                  icon: const Icon(Icons.add_circle_rounded),
                  color: AppColors.green,
                  tooltip: 'Add',
                ),
              ],
            ),
            if (_warningText != null) ...[
              SizedBox(height: AppResponsive.value(context, 8)),
              Text(
                _warningText!,
                style: TextStyle(
                  color: AppColors.errorRed,
                  fontSize: AppResponsive.font(context, 12),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'Cancel',
            style: TextStyle(color: AppColors.mutedGreen),
          ),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_selected),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.green,
            foregroundColor: Colors.white,
          ),
          child: const Text('Done'),
        ),
      ],
    );
  }
}
