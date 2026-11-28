import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_action_button.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../onboarding/domain/entities/onboarding_profile.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';
import '../bloc/meal_plan_bloc.dart';
import '../widgets/meal_plan_widgets.dart';

/// AI Meal Plan Generator, Preview & Edit screen (Figma node 206:4892).
class AiPlanGenerateScreen extends StatefulWidget {
  const AiPlanGenerateScreen({super.key, this.initialDurationDays = 1});

  final int initialDurationDays;

  @override
  State<AiPlanGenerateScreen> createState() => _AiPlanGenerateScreenState();
}

class _AiPlanGenerateScreenState extends State<AiPlanGenerateScreen> {
  static const _patternOptions = [
    '3 meals + 1 snack',
    '3 meals',
    '2 meals + 2 snacks',
  ];
  static const _goalOptions = [
    'Lose weight',
    'Maintain weight',
    'Build muscle',
    'Improve energy',
  ];
  static const _defaultPantry = [
    'Chicken breast',
    'Rolled oats',
    'Greek yogurt',
    'Salmon',
    'Chickpeas',
    'Spinach',
    'Avocado',
  ];

  late int _selectedDuration;
  String? _goalOverride;
  String _mealPattern = _patternOptions.first;
  late List<String> _pantryCatalog;
  late List<String> _selectedPantry;
  bool _seededFromProfile = false;

  @override
  void initState() {
    super.initState();
    _selectedDuration = const [1, 3, 7].contains(widget.initialDurationDays)
        ? widget.initialDurationDays
        : 1;
    _pantryCatalog = List<String>.from(_defaultPantry);
    _selectedPantry = ['Chicken breast', 'Rolled oats', 'Chickpeas'];
  }

  OnboardingProfile? _maybeProfile(BuildContext context) {
    try {
      return BlocProvider.of<OnboardingBloc>(
        context,
        listen: true,
      ).state.profile;
    } catch (_) {
      return null;
    }
  }

  void _syncInitialPantryFromProfile(OnboardingProfile? profile) {
    if (_seededFromProfile || profile == null) return;
    _seededFromProfile = true;
    final favorites = profile.favoriteFoods
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (favorites.isNotEmpty) {
      final merged = <String>[...favorites];
      for (final item in _defaultPantry) {
        if (!merged.any((m) => m.toLowerCase() == item.toLowerCase())) {
          merged.add(item);
        }
      }
      _pantryCatalog = merged;
      _selectedPantry = List<String>.from(favorites.take(5));
    }
  }

  String _effectiveGoalSummary(OnboardingProfile? profile) {
    final goalName = _goalOverride ?? profile?.goal ?? 'Balanced nutrition';
    final targets = profile?.effectiveTargets;
    if (targets != null) {
      return '$goalName (${targets.calories} kcal/day)';
    }
    return goalName;
  }

  void _openGoalPicker(BuildContext context, OnboardingProfile? profile) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.all(AppResponsive.value(sheetCtx, 20)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Choose goal focus',
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(sheetCtx, 17),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: AppResponsive.value(sheetCtx, 12)),
                ..._goalOptions.map((option) {
                  final current = _goalOverride ?? profile?.goal;
                  final selected = current == option;
                  return ListTile(
                    title: Text(option),
                    trailing: selected
                        ? const Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.darkGreen,
                          )
                        : null,
                    onTap: () {
                      setState(() => _goalOverride = option);
                      Navigator.of(sheetCtx).pop();
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  void _cycleMealPattern() {
    final nextIdx =
        (_patternOptions.indexOf(_mealPattern) + 1) % _patternOptions.length;
    setState(() => _mealPattern = _patternOptions[nextIdx]);
  }

  @override
  Widget build(BuildContext context) {
    final profile = _maybeProfile(context);
    _syncInitialPantryFromProfile(profile);

    return BlocConsumer<MealPlanBloc, MealPlanState>(
      listener: (context, state) {
        if (state.errorMessage != null) {
          AppToast.show(
            context,
            message: state.errorMessage!,
            type: AppToastType.error,
          );
        } else if (state.feedbackMessage != null) {
          AppToast.show(
            context,
            message: state.feedbackMessage!,
            type: AppToastType.success,
          );
        }
      },
      builder: (context, state) {
        final draft = state.draftPlan;
        final headerHeight = AppOverlayScaffold.contentTop(
          context,
          AppResponsive.standardHeaderHeight,
        );

        return AppOverlayScaffold(
          header: MealSubHeader(
            title: 'Make room for good food.',
            subtitle: 'AI Meal Plan Generator, Preview & Edit',
            onBack: () => context.pop(),
          ),
          body: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppResponsive.value(context, 20),
              headerHeight + AppResponsive.value(context, 14),
              AppResponsive.value(context, 20),
              AppResponsive.value(context, 32),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // "Start with you" Card
                _buildStartWithYouCard(context, state, profile),
                SizedBox(height: AppResponsive.value(context, 24)),

                // If draft is generated, show "Make it your own" section
                if (draft != null) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Make it your own',
                        style: TextStyle(
                          color: AppColors.darkGreen,
                          fontSize: AppResponsive.font(context, 18),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: AppResponsive.value(context, 10),
                          vertical: AppResponsive.value(context, 4),
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.softGreen,
                          borderRadius: BorderRadius.circular(100),
                        ),
                        child: Text(
                          'AI Draft ready',
                          style: TextStyle(
                            color: AppColors.green,
                            fontSize: AppResponsive.font(context, 11),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: AppResponsive.value(context, 14)),
                  ...draft.meals.map((meal) {
                    final isThisCycling =
                        state.isCyclingMeal && state.cyclingMealId == meal.id;
                    return PlannedMealCard(
                      meal: meal,
                      showActions: true,
                      isCycling: isThisCycling,
                      onCycleAlternative: () {
                        context.read<MealPlanBloc>().add(
                          MealPlanAlternativeCycled(
                            mealId: meal.id,
                            isForDraft: true,
                          ),
                        );
                      },
                      onReplaceFromDiscover: () {
                        context.pushNamed(
                          'recipe-search',
                          queryParameters: {
                            'replaceMealId': meal.id,
                            'isDraft': 'true',
                          },
                        );
                      },
                    );
                  }),
                  SizedBox(height: AppResponsive.value(context, 18)),
                  PlannedNutritionCard(nutrition: draft.nutrition),
                  SizedBox(height: AppResponsive.value(context, 24)),
                  AppActionButton(
                    label: 'Approve & save plan',
                    onPressed: () {
                      context.read<MealPlanBloc>().add(MealPlanApproved(draft));
                      context.pop();
                    },
                  ),
                  SizedBox(height: AppResponsive.value(context, 32)),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStartWithYouCard(
    BuildContext context,
    MealPlanState state,
    OnboardingProfile? profile,
  ) {
    final diets =
        profile?.dietaryPreferences
            .where((d) => d != 'No preference')
            .toList() ??
        const [];
    final dietSummary = diets.isEmpty ? 'Balanced diet' : diets.join(', ');
    final allergies = profile?.activeAllergies.toList() ?? const [];
    final allergySummary = allergies.isEmpty
        ? 'No active food allergies enforced'
        : '${allergies.join(', ')} excluded automatically from your profile';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(AppResponsive.value(context, 18)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 24)),
        border: Border.all(color: const Color(0xFFE5ECE0), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkGreen.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(
                  color: AppColors.softGreen,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: AppColors.green,
                  size: 16,
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 8)),
              Text(
                'Start with you',
                style: TextStyle(
                  color: AppColors.darkGreen,
                  fontSize: AppResponsive.font(context, 16),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 14)),
          _buildFieldLabel(context, 'Primary goal & calorie target'),
          InkWell(
            onTap: () => _openGoalPicker(context, profile),
            borderRadius: BorderRadius.circular(
              AppResponsive.value(context, 12),
            ),
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(
                horizontal: AppResponsive.value(context, 14),
                vertical: AppResponsive.value(context, 10),
              ),
              decoration: BoxDecoration(
                color: const Color(0xFFF7F9F5),
                borderRadius: BorderRadius.circular(
                  AppResponsive.value(context, 12),
                ),
                border: Border.all(color: const Color(0xFFE2EAD8)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      _effectiveGoalSummary(profile),
                      style: TextStyle(
                        color: AppColors.darkGreen,
                        fontSize: AppResponsive.font(context, 13),
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: AppColors.green,
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 14)),
          _buildFieldLabel(context, 'Plan duration'),
          Wrap(
            spacing: AppResponsive.value(context, 8),
            runSpacing: AppResponsive.value(context, 8),
            children: [1, 3, 7].map((days) {
              final isSelected = _selectedDuration == days;
              return ChoiceChip(
                label: Text('$days ${days == 1 ? "day" : "days"}'),
                selected: isSelected,
                selectedColor: AppColors.green,
                checkmarkColor: Colors.white,
                backgroundColor: const Color(0xFFF7F9F5),
                labelStyle: TextStyle(
                  color: isSelected ? Colors.white : AppColors.darkGreen,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  fontSize: AppResponsive.font(context, 12),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(100),
                  side: BorderSide(
                    color: isSelected
                        ? AppColors.green
                        : const Color(0xFFE2EAD8),
                  ),
                ),
                onSelected: (val) {
                  if (val) setState(() => _selectedDuration = days);
                },
              );
            }).toList(),
          ),
          SizedBox(height: AppResponsive.value(context, 14)),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFieldLabel(context, 'Meal pattern (tap to change)'),
                    InkWell(
                      onTap: _cycleMealPattern,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: double.infinity,
                        padding: EdgeInsets.symmetric(
                          horizontal: AppResponsive.value(context, 12),
                          vertical: AppResponsive.value(context, 9),
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF7F9F5),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2EAD8)),
                        ),
                        child: Text(
                          _mealPattern,
                          style: TextStyle(
                            color: AppColors.darkGreen,
                            fontSize: AppResponsive.font(context, 12),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 10)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFieldLabel(context, 'Diet preference'),
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: AppResponsive.value(context, 12),
                        vertical: AppResponsive.value(context, 9),
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7F9F5),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2EAD8)),
                      ),
                      child: Text(
                        dietSummary,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.darkGreen,
                          fontSize: AppResponsive.font(context, 12),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 14)),
          _buildFieldLabel(context, 'Available in your kitchen / pantry'),
          Wrap(
            spacing: AppResponsive.value(context, 6),
            runSpacing: AppResponsive.value(context, 6),
            children: _pantryCatalog.map((item) {
              final selected = _selectedPantry.contains(item);
              return FilterChip(
                label: Text(item),
                selected: selected,
                showCheckmark: false,
                selectedColor: AppColors.green,
                backgroundColor: const Color(0xFFE1E8D6),
                labelStyle: TextStyle(
                  color: selected ? Colors.white : AppColors.darkGreen,
                  fontSize: AppResponsive.font(context, 11),
                  fontWeight: FontWeight.w600,
                ),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onSelected: (isNowSelected) {
                  setState(() {
                    if (isNowSelected) {
                      _selectedPantry.add(item);
                    } else {
                      _selectedPantry.remove(item);
                    }
                  });
                },
              );
            }).toList(),
          ),
          SizedBox(height: AppResponsive.value(context, 14)),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: AppResponsive.value(context, 12),
              vertical: AppResponsive.value(context, 8),
            ),
            decoration: BoxDecoration(
              color: allergies.isEmpty
                  ? const Color(0xFFF3F6EC)
                  : const Color(0xFFFDF3EC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: allergies.isEmpty
                    ? const Color(0xFFDDE6CC)
                    : const Color(0xFFF4DEC9),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.shield_outlined,
                  color: allergies.isEmpty
                      ? AppColors.green
                      : const Color(0xFFC76D28),
                  size: 16,
                ),
                SizedBox(width: AppResponsive.value(context, 8)),
                Expanded(
                  child: Text(
                    allergySummary,
                    style: TextStyle(
                      color: allergies.isEmpty
                          ? AppColors.darkGreen
                          : const Color(0xFF8C4710),
                      fontSize: AppResponsive.font(context, 11),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 18)),
          AppActionButton(
            label: state.isGeneratingAi
                ? 'Generating tailored plan...'
                : 'Generate draft plan',
            onPressed: state.isGeneratingAi
                ? null
                : () {
                    context.read<MealPlanBloc>().add(
                      MealPlanAiGenerationRequested(
                        goal: _effectiveGoalSummary(profile),
                        durationDays: _selectedDuration,
                        availableFoods: _selectedPantry,
                        mealPattern: _mealPattern,
                      ),
                    );
                  },
          ),
        ],
      ),
    );
  }

  Widget _buildFieldLabel(BuildContext context, String text) {
    return Padding(
      padding: EdgeInsets.only(bottom: AppResponsive.value(context, 6)),
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.darkGreen.withValues(alpha: 0.7),
          fontSize: AppResponsive.font(context, 12),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
