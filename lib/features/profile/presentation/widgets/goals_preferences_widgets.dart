import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../nutrition/presentation/cubit/food_check_cubit.dart';

// Goals & Dietary Preferences sections, matching the Figma "Goals & Dietary
// Preferences" frame (206:5938) at the 390 reference width. See
// docs/figma/profile/goals-dietary-preferences/design-notes.md. The header
// is the shared AppFlowHeader.

TextStyle _cardTitleStyle(BuildContext context) => TextStyle(
  color: AppColors.darkGreen,
  fontSize: AppResponsive.font(context, 18),
  fontWeight: FontWeight.w800,
);

TextStyle _bodyStyle(BuildContext context) => TextStyle(
  color: AppColors.mutedGreen,
  fontSize: AppResponsive.font(context, 13),
  height: 1.45,
);

/// Rounded section card (surface green unless [backgroundColor] is set).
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
    double v(double base) => AppResponsive.value(context, base);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(v(18), v(18), v(18), v(20)),
      decoration: BoxDecoration(
        color: backgroundColor ?? AppColors.surfaceGreen,
        borderRadius: BorderRadius.circular(v(30)),
      ),
      child: child,
    );
  }
}

/// Selected item chip: dark green with a lime check.
class PreferencesSelectionChip extends StatelessWidget {
  const PreferencesSelectionChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Semantics(
      label: '$label, selected',
      excludeSemantics: true,
      child: Container(
        constraints: BoxConstraints(minHeight: v(36)),
        padding: EdgeInsets.fromLTRB(v(10), v(7), v(14), v(7)),
        decoration: BoxDecoration(
          color: AppColors.green,
          borderRadius: BorderRadius.circular(v(30)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_rounded, color: AppColors.lime, size: v(15)),
            SizedBox(width: v(6)),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: AppColors.cream,
                  fontSize: AppResponsive.font(context, 13),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 44×44 pencil button.
class _EditIconButton extends StatelessWidget {
  const _EditIconButton({required this.tooltip, required this.onPressed});

  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      constraints: BoxConstraints.tight(
        Size.square(AppResponsive.value(context, 44)),
      ),
      padding: EdgeInsets.zero,
      icon: Icon(
        Icons.edit_outlined,
        color: AppColors.darkGreen,
        size: AppResponsive.value(context, 22),
      ),
    );
  }
}

/// "Your goal": target icon, goal name, summary and edit action. "Body
/// metrics" (not in Figma) keeps the existing metrics editor reachable.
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
    double v(double base) => AppResponsive.value(context, base);
    return GoalsSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text('Your goal', style: _cardTitleStyle(context)),
                ),
              ),
              TextButton.icon(
                onPressed: onEditMetrics,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.darkGreen,
                  minimumSize: Size(0, v(40)),
                  padding: EdgeInsets.symmetric(horizontal: v(6)),
                ),
                icon: Icon(Icons.straighten_rounded, size: v(16)),
                label: Text(
                  'Body metrics',
                  style: TextStyle(
                    fontSize: AppResponsive.font(context, 13),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: v(8)),
          Semantics(
            button: true,
            label: 'Goal, $goal. $metricsSummary. Change goal',
            excludeSemantics: true,
            child: InkWell(
              onTap: onEditGoal,
              borderRadius: BorderRadius.circular(v(20)),
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: v(4)),
                child: Row(
                  children: [
                    Container(
                      width: v(44),
                      height: v(44),
                      decoration: const BoxDecoration(
                        color: AppColors.green,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.track_changes_rounded,
                        color: AppColors.cream,
                        size: v(24),
                      ),
                    ),
                    SizedBox(width: v(12)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            goal,
                            style: TextStyle(
                              color: AppColors.darkGreen,
                              fontSize: AppResponsive.font(context, 15),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: v(3)),
                          Text(
                            metricsSummary,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.mutedGreen,
                              fontSize: AppResponsive.font(context, 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: v(8)),
                    Icon(
                      Icons.edit_outlined,
                      color: AppColors.darkGreen,
                      size: v(22),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Soft green "Allergies" card: chips, the cross-contact note and "Edit
/// allergies".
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
    double v(double base) => AppResponsive.value(context, base);
    return GoalsSectionCard(
      backgroundColor: AppColors.softGreen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text('Allergies', style: _cardTitleStyle(context)),
          ),
          SizedBox(height: v(14)),
          if (allergies.isEmpty)
            Text('No allergies selected', style: _bodyStyle(context))
          else
            Wrap(
              spacing: v(8),
              runSpacing: v(8),
              children: [
                for (final item in allergies)
                  PreferencesSelectionChip(label: item),
              ],
            ),
          SizedBox(height: v(14)),
          Text(
            'Always check ingredient lists and food labels for cross-contact '
            'risk. AI suggestions may miss trace ingredients.',
            style: _bodyStyle(context),
          ),
          SizedBox(height: v(16)),
          SizedBox(
            height: v(48),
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
                  Flexible(
                    child: Text(
                      'Edit allergies',
                      style: TextStyle(
                        fontSize: AppResponsive.font(context, 15),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  SizedBox(width: v(8)),
                  Icon(Icons.chevron_right_rounded, size: v(22)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Your daily targets": calories, macros and water as editable pills.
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
    this.explanation,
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

  /// How the calorie target was worked out; null for custom targets.
  final String? explanation;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final rows = [
      ('calories', 'Calories', 'kcal', calories, AppColors.cream),
      ('protein', 'Protein', 'g', proteinGrams, AppColors.softGreen),
      ('carbs', 'Carbohydrates', 'g', carbsGrams, AppColors.yellow),
      ('fat', 'Fat', 'g', fatGrams, AppColors.peach),
      ('water', 'Water', 'ml', waterMl, AppColors.softGreen),
    ];
    return GoalsSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    'Your daily targets',
                    style: _cardTitleStyle(context),
                  ),
                ),
              ),
              if (isCustom)
                TextButton(
                  onPressed: onResetAuto,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.darkGreen,
                    minimumSize: Size(0, v(40)),
                  ),
                  child: Text(
                    'Reset auto',
                    style: TextStyle(
                      fontSize: AppResponsive.font(context, 13),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: v(10)),
          Text(
            'These targets shape future meal plans and AI recommendations. '
            'Editing and saving here does not alter already-logged entries or '
            'saved plans.',
            style: _bodyStyle(context),
          ),
          if (!isCustom && explanation != null) ...[
            SizedBox(height: v(8)),
            Text(explanation!, style: _bodyStyle(context)),
          ],
          for (final row in rows) ...[
            SizedBox(height: v(14)),
            _TargetPillRow(
              label: row.$2,
              value: row.$4,
              unit: row.$3,
              fillColor: row.$5,
              onTap: () => onEditField(row.$1, row.$2, row.$3, row.$4),
            ),
          ],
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
    double v(double base) => AppResponsive.value(context, base);
    final number = _formatTargetNumber(value);
    return Row(
      children: [
        // Shrinks instead of breaking a word next to the pill.
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 15),
              ),
            ),
          ),
        ),
        SizedBox(width: v(10)),
        Semantics(
          button: true,
          label: '$label target, $number $unit. Edit',
          excludeSemantics: true,
          child: Material(
            color: fillColor,
            shape: const StadiumBorder(
              side: BorderSide(color: AppColors.borderGreen),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Container(
                width: v(150),
                constraints: BoxConstraints(minHeight: v(44)),
                padding: EdgeInsets.fromLTRB(v(14), v(6), v(12), v(6)),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        number,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.darkGreen,
                          fontSize: AppResponsive.font(context, 15),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      unit,
                      style: TextStyle(
                        color: AppColors.mutedGreen,
                        fontSize: AppResponsive.font(context, 13),
                      ),
                    ),
                    SizedBox(width: v(8)),
                    Icon(
                      Icons.edit_outlined,
                      size: v(18),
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

/// "Dietary pattern": the selected pattern with a menu to change it.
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
    double v(double base) => AppResponsive.value(context, base);
    return GoalsSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text('Dietary pattern', style: _cardTitleStyle(context)),
          ),
          SizedBox(height: v(12)),
          Semantics(
            button: true,
            label: 'Dietary pattern, $selectedPattern',
            hint: 'Double tap to change',
            excludeSemantics: true,
            child: PopupMenuButton<String>(
              onSelected: onPatternChanged,
              tooltip: 'Dietary pattern',
              color: AppColors.cream,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(v(18)),
              ),
              itemBuilder: (_) => [
                for (final pattern in patterns)
                  PopupMenuItem<String>(
                    value: pattern,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            pattern,
                            style: TextStyle(
                              color: AppColors.darkGreen,
                              fontSize: AppResponsive.font(context, 15),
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
                            size: v(18),
                          ),
                      ],
                    ),
                  ),
              ],
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: v(48)),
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
                              fontSize: AppResponsive.font(context, 15),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: v(4)),
                          Text(
                            'Saved from onboarding · Tap to change',
                            style: _bodyStyle(context),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppColors.darkGreen,
                      size: v(24),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Food preferences": excluded ingredients and foods you like, each with an
/// edit action, and the note that allergies always win.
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
    double v(double base) => AppResponsive.value(context, base);
    Widget section({
      required String title,
      required List<String> items,
      required String empty,
      required String tooltip,
      required VoidCallback onEdit,
    }) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 15),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: v(10)),
                if (items.isEmpty)
                  Text(empty, style: _bodyStyle(context))
                else
                  Wrap(
                    spacing: v(8),
                    runSpacing: v(8),
                    children: [
                      for (final item in items)
                        PreferencesSelectionChip(label: item),
                    ],
                  ),
              ],
            ),
          ),
          SizedBox(width: v(8)),
          _EditIconButton(tooltip: tooltip, onPressed: onEdit),
        ],
      );
    }

    return GoalsSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text('Food preferences', style: _cardTitleStyle(context)),
          ),
          SizedBox(height: v(14)),
          section(
            title: 'Allergies & foods to avoid',
            items: excludedIngredients,
            empty: 'No excluded ingredients',
            tooltip: 'Edit excluded ingredients',
            onEdit: onEditExcluded,
          ),
          Padding(
            padding: EdgeInsets.symmetric(vertical: v(14)),
            child: const Divider(
              height: 1,
              thickness: 1,
              color: AppColors.borderGreen,
            ),
          ),
          section(
            title: 'Foods you like',
            items: likedFoods,
            empty: 'Tap edit to add favorite foods',
            tooltip: 'Edit foods you like',
            onEdit: onEditLiked,
          ),
          SizedBox(height: v(14)),
          Text(
            'Preferences guide Discover filters and AI suggestions. They are '
            'separate from — and cannot override — your allergy restriction.',
            style: _bodyStyle(context),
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
///
/// [checkFood] checks a custom entry with the AI service before it is added
/// (foods only: never pass it for allergies or other health data).
Future<List<String>?> showMultiSelectChipDialog(
  BuildContext context, {
  required String title,
  required String subtitle,
  required List<String> suggestions,
  required List<String> initialSelected,
  required String customHint,
  List<String> blockedItems = const [],
  Future<FoodCheckResult> Function(String name)? checkFood,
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
      checkFood: checkFood,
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
    required this.checkFood,
  });

  final String title;
  final String subtitle;
  final List<String> suggestions;
  final List<String> initialSelected;
  final String customHint;
  final List<String> blockedItems;
  final Future<FoodCheckResult> Function(String name)? checkFood;

  @override
  State<_MultiSelectChipDialog> createState() => _MultiSelectChipDialogState();
}

class _MultiSelectChipDialogState extends State<_MultiSelectChipDialog> {
  late final List<String> _options;
  late final List<String> _selected;
  final TextEditingController _customController = TextEditingController();
  String? _warningText;

  /// A custom entry is being checked with the AI service.
  bool _checking = false;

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

  Future<void> _addCustom() async {
    var raw = _customController.text.trim();
    if (raw.isEmpty || _checking) return;
    if (_isBlocked(raw)) {
      setState(() {
        _warningText =
            '$raw conflicts with your allergy restrictions and cannot be added.';
      });
      return;
    }
    final check = widget.checkFood;
    if (check != null) {
      setState(() {
        _checking = true;
        _warningText = null;
      });
      final result = await check(raw);
      if (!mounted) return;
      setState(() => _checking = false);
      if (!result.isFood) {
        setState(() => _warningText = result.notFoodMessage);
        return;
      }
      raw = result.name;
      if (_isBlocked(raw)) {
        setState(() {
          _warningText =
              '$raw conflicts with your allergy restrictions and cannot be added.';
        });
        return;
      }
      if (result.couldNotCheck) {
        AppToast.show(
          context,
          message: result.addedAsTypedMessage,
          type: AppToastType.warning,
        );
      }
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
                    enabled: !_checking,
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
                  onPressed: _checking ? null : _addCustom,
                  icon: _checking
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.green,
                          ),
                        )
                      : const Icon(Icons.add_circle_rounded),
                  color: AppColors.green,
                  tooltip: _checking ? 'Checking food' : 'Add',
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
