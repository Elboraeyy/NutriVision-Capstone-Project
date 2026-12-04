import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';

// AI Plan Generate sections, matching the Figma "AI Plan Generate" frame
// (206:4892) at the 390 reference width. See
// docs/figma/meal_plan/ai-plan-generate/design-notes.md.

/// "Start with you" card holding the draft inputs. The caller supplies the
/// field rows; this card adds the title, the "Draft inputs" tag and the intro.
class AiPlanInputsCard extends StatelessWidget {
  const AiPlanInputsCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(v(18), v(20), v(18), v(20)),
      decoration: BoxDecoration(
        color: AppColors.surfaceGreen,
        borderRadius: BorderRadius.circular(v(30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    'Start with you',
                    style: TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: AppResponsive.font(context, 20),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              SizedBox(width: v(8)),
              Text(
                'Draft inputs',
                style: TextStyle(
                  color: AppColors.darkGreen,
                  fontSize: AppResponsive.font(context, 13),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          SizedBox(height: v(14)),
          const AiPlanHelperText(
            'Uses your saved goal, food preferences and allergies. Edit draft '
            'choices without clearing restrictions.',
          ),
          ...children,
        ],
      ),
    );
  }
}

/// Bold field label above an input row, with the Figma gap above it.
class AiPlanFieldLabel extends StatelessWidget {
  const AiPlanFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        top: AppResponsive.value(context, 18),
        bottom: AppResponsive.value(context, 10),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.darkGreen,
          fontSize: AppResponsive.font(context, 14),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Small muted helper line used under fields and actions.
class AiPlanHelperText extends StatelessWidget {
  const AiPlanHelperText(this.text, {super.key, this.topGap = 0});

  final String text;
  final double topGap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: AppResponsive.value(context, topGap)),
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.mutedGreen,
          fontSize: AppResponsive.font(context, 13),
          height: 1.4,
        ),
      ),
    );
  }
}

/// White rounded field that shows a value. With [onTap] it opens a picker
/// (chevron); without it the value is read-only (calendar icon).
class AiPlanSelectField extends StatelessWidget {
  const AiPlanSelectField({
    super.key,
    required this.label,
    required this.value,
    this.onTap,
    this.readOnlyIcon = Icons.calendar_today_rounded,
    this.trailingIcon,
  });

  /// Field name for assistive technology, e.g. "Your goal".
  final String label;
  final String value;
  final VoidCallback? onTap;
  final IconData readOnlyIcon;

  /// Icon shown when the field is tappable; a dropdown arrow by default.
  final IconData? trailingIcon;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final radius = BorderRadius.circular(v(16));
    final interactive = onTap != null;
    return Semantics(
      button: interactive,
      label: '$label, $value',
      hint: interactive ? 'Double tap to change' : null,
      onTap: onTap,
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
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: v(50)),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: v(14), vertical: v(10)),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      value,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.darkGreen,
                        fontSize: AppResponsive.font(context, 14),
                      ),
                    ),
                  ),
                  SizedBox(width: v(8)),
                  Icon(
                    interactive
                        ? (trailingIcon ?? Icons.keyboard_arrow_down_rounded)
                        : readOnlyIcon,
                    color: AppColors.darkGreen,
                    size: v(interactive && trailingIcon == null ? 24 : 18),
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

/// Plan duration pills ("1 day", "3 days", "7 days").
class AiPlanDurationPills extends StatelessWidget {
  const AiPlanDurationPills({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final List<int> options;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Wrap(
      spacing: v(10),
      runSpacing: v(8),
      children: [
        for (final days in options)
          _AiPlanPill(
            label: '$days ${days == 1 ? 'day' : 'days'}',
            semanticsLabel: 'Plan duration $days ${days == 1 ? 'day' : 'days'}',
            selected: days == selected,
            onTap: () => onSelected(days),
          ),
      ],
    );
  }
}

/// Day selector for a multi-day draft: one pill per generated day
/// ("Day 1 · Mon 30"), scrolling horizontally when it does not fit.
class AiPlanDayTabs extends StatelessWidget {
  const AiPlanDayTabs({
    super.key,
    required this.dates,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<DateTime> dates;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (var i = 0; i < dates.length; i++) ...[
            if (i > 0) SizedBox(width: v(8)),
            _AiPlanPill(
              label: 'Day ${i + 1} · ${DateFormat('EEE d').format(dates[i])}',
              semanticsLabel:
                  'Day ${i + 1} of ${dates.length}, '
                  '${DateFormat('EEEE, MMMM d').format(dates[i])}',
              selected: i == selectedIndex,
              onTap: () => onSelected(i),
            ),
          ],
        ],
      ),
    );
  }
}

class _AiPlanPill extends StatelessWidget {
  const _AiPlanPill({
    required this.label,
    required this.semanticsLabel,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String semanticsLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Semantics(
      button: true,
      selected: selected,
      label: semanticsLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.green : AppColors.softGreen,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: v(36), minWidth: v(60)),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: v(14), vertical: v(8)),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  style: TextStyle(
                    color: selected ? AppColors.cream : AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 13),
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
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

/// "Available foods" search field plus the selected food chips. Submitting
/// the field adds a food; tapping a chip removes it.
class AiPlanFoodsInput extends StatefulWidget {
  const AiPlanFoodsInput({
    super.key,
    required this.foods,
    required this.onAdded,
    required this.onRemoved,
  });

  final List<String> foods;
  final ValueChanged<String> onAdded;
  final ValueChanged<String> onRemoved;

  @override
  State<AiPlanFoodsInput> createState() => _AiPlanFoodsInputState();
}

class _AiPlanFoodsInputState extends State<AiPlanFoodsInput> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit(String raw) {
    final food = raw.trim();
    if (food.isEmpty) return;
    widget.onAdded(food);
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(v(16)),
      borderSide: const BorderSide(color: AppColors.borderGreen),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          textInputAction: TextInputAction.done,
          textCapitalization: TextCapitalization.sentences,
          onSubmitted: _submit,
          style: TextStyle(
            color: AppColors.darkGreen,
            fontSize: AppResponsive.font(context, 14),
          ),
          decoration: InputDecoration(
            hintText: 'Add available foods',
            hintStyle: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 14),
            ),
            filled: true,
            fillColor: Colors.white,
            isDense: true,
            contentPadding: EdgeInsets.symmetric(
              horizontal: v(14),
              vertical: v(15),
            ),
            prefixIcon: Icon(
              Icons.search_rounded,
              color: AppColors.darkGreen,
              size: v(22),
            ),
            border: border,
            enabledBorder: border,
            focusedBorder: border.copyWith(
              borderSide: const BorderSide(color: AppColors.green, width: 1.5),
            ),
          ),
        ),
        if (widget.foods.isNotEmpty) ...[
          SizedBox(height: v(14)),
          Wrap(
            spacing: v(8),
            runSpacing: v(8),
            children: [
              for (final food in widget.foods)
                _AiPlanFoodChip(
                  label: food,
                  onRemove: () => widget.onRemoved(food),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _AiPlanFoodChip extends StatelessWidget {
  const _AiPlanFoodChip({required this.label, required this.onRemove});

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Semantics(
      button: true,
      label: '$label, selected. Remove from available foods',
      excludeSemantics: true,
      child: Material(
        color: AppColors.green,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onRemove,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: v(36)),
            child: Padding(
              padding: EdgeInsets.fromLTRB(v(10), v(7), v(14), v(7)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_rounded, color: AppColors.lime, size: v(16)),
                  SizedBox(width: v(6)),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
          ),
        ),
      ),
    );
  }
}

/// Peach allergy card listing the saved allergies that drafts exclude.
class AiPlanAllergyCard extends StatelessWidget {
  const AiPlanAllergyCard({super.key, required this.allergies});

  final List<String> allergies;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final hasAllergies = allergies.isNotEmpty;
    final status = hasAllergies
        ? '${allergies.join(', ')} · Saved'
        : 'No allergies saved';
    final body = hasAllergies
        ? 'Saved allergies stay excluded from every draft. Check ingredient '
              'labels before cooking.'
        : 'Add allergies in Profile to keep them out of every draft.';
    return Semantics(
      container: true,
      label: 'Allergies. $status. $body',
      excludeSemantics: true,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(v(18), v(18), v(18), v(20)),
        decoration: BoxDecoration(
          color: AppColors.peach,
          borderRadius: BorderRadius.circular(v(30)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(top: v(18)),
              child: Icon(
                Icons.error_outline_rounded,
                color: AppColors.darkGreen,
                size: v(44),
              ),
            ),
            SizedBox(width: v(16)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Allergies',
                    style: TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: AppResponsive.font(context, 20),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: v(6)),
                  Text(
                    status,
                    style: TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: AppResponsive.font(context, 15),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: v(4)),
                  Text(
                    body,
                    style: TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: AppResponsive.font(context, 13),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Section title with an optional trailing label, e.g. "Make it your own" and
/// the draft date.
class AiPlanSectionTitle extends StatelessWidget {
  const AiPlanSectionTitle({super.key, required this.title, this.trailing});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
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
        if (trailing != null) ...[
          SizedBox(width: AppResponsive.value(context, 8)),
          Text(
            trailing!,
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 14),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ],
    );
  }
}

/// One option in [showAiPlanOptionsSheet].
typedef AiPlanOption<T> = ({T value, String label});

/// Bottom sheet listing [options]; resolves to the chosen value, or null when
/// dismissed.
Future<T?> showAiPlanOptionsSheet<T>(
  BuildContext context, {
  required String title,
  required List<AiPlanOption<T>> options,
  required T selected,
}) {
  return showModalBottomSheet<T>(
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
      return SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(v(12), 0, v(12), v(16)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(v(12), 0, v(12), v(8)),
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: AppResponsive.font(sheetContext, 18),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              for (final option in options)
                Semantics(
                  selected: option.value == selected,
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(v(16)),
                    ),
                    title: Text(
                      option.label,
                      style: TextStyle(
                        color: AppColors.darkGreen,
                        fontSize: AppResponsive.font(sheetContext, 15),
                        fontWeight: option.value == selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                    trailing: option.value == selected
                        ? const Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.green,
                          )
                        : null,
                    onTap: () => Navigator.of(sheetContext).pop(option.value),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
