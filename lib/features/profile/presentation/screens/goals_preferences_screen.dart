import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_action_button.dart';
import '../../../../core/widgets/app_floating_navigation_bar.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/app_flow_header.dart';
import '../../../onboarding/domain/entities/nutrition_targets.dart';
import '../../../onboarding/domain/entities/onboarding_profile.dart';
import '../../../onboarding/domain/services/nutrition_target_calculator.dart';
import '../../../nutrition/presentation/cubit/food_check_cubit.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';
import '../widgets/goals_preferences_widgets.dart';
import '../widgets/profile_widgets.dart';

/// Goals & Dietary Preferences (Figma "Goals & Dietary Preferences",
/// 206:5938, route `profile-preferences`). Edits a draft of the saved
/// onboarding profile; "Save changes" stores it through [OnboardingBloc].
class GoalsPreferencesScreen extends StatefulWidget {
  const GoalsPreferencesScreen({super.key});

  /// Header height below the status bar at the 390 reference width.
  static const double headerHeight = 160;

  /// How far the green header continues behind the first card.
  static const double cardOverlap = 38;

  @override
  State<GoalsPreferencesScreen> createState() => _GoalsPreferencesScreenState();
}

class _GoalsPreferencesScreenState extends State<GoalsPreferencesScreen> {
  static const _goalOptions = [
    'Lose weight',
    'Maintain weight',
    'Build muscle',
    'Improve energy',
    'Eat healthier',
  ];
  static const _allergyOptions = [
    'Peanuts',
    'Tree nuts',
    'Dairy',
    'Eggs',
    'Gluten',
    'Soy',
    'Fish',
    'Shellfish',
  ];
  static const _dietOptions = [
    'No preference',
    'Flexitarian',
    'Vegetarian',
    'Vegan',
    'Pescatarian',
    'Keto / Low-carb',
    'High-protein',
  ];
  static const _excludedSuggestions = [
    'Alcohol',
    'Pork',
    'Refined sugar',
    'Deep-fried foods',
    'Processed meats',
    'Artificial sweeteners',
  ];
  static const _foodSuggestions = [
    'Oats',
    'Berries',
    'Salmon',
    'Grilled chicken',
    'Greek yogurt',
    'Avocado',
    'Chickpeas',
    'Spinach',
    'Quinoa',
    'Eggs',
  ];

  late OnboardingProfile _savedBaseline;
  late OnboardingProfile _draft;
  late int _calories;
  late int _protein;
  late int _carbs;
  late int _fat;
  late int _water;
  bool _targetsEditedManually = false;
  bool _hasUnsavedChanges = false;

  @override
  void initState() {
    super.initState();
    OnboardingProfile initial = const OnboardingProfile();
    try {
      initial = BlocProvider.of<OnboardingBloc>(
        context,
        listen: false,
      ).state.profile;
    } catch (_) {}
    _savedBaseline = initial;
    _loadDraftFrom(initial);
  }

  void _loadDraftFrom(OnboardingProfile source) {
    _draft = source;
    final t = source.effectiveTargets;
    _calories = t.calories;
    _protein = t.proteinGrams;
    _carbs = t.carbsGrams;
    _fat = t.fatGrams;
    _water = t.waterMl;
    _targetsEditedManually = source.customTargets != null;
    _hasUnsavedChanges = false;
  }

  void _recalculateAutoTargets() {
    final auto = NutritionTargetCalculator.calculate(
      _draft.copyWith(clearCustomTargets: true),
    );
    _calories = auto.calories;
    _protein = auto.proteinGrams;
    _carbs = auto.carbsGrams;
    _fat = auto.fatGrams;
    _water = auto.waterMl;
  }

  Future<void> _editGoal() async {
    final selected = await showGoalSelectionDialog(
      context,
      currentGoal: _draft.goal ?? 'Eat healthier',
      options: _goalOptions,
    );
    if (selected == null || !mounted) return;
    setState(() {
      _draft = _draft.copyWith(
        goal: selected,
        clearCustomTargets: !_targetsEditedManually,
      );
      if (!_targetsEditedManually) _recalculateAutoTargets();
      _hasUnsavedChanges = true;
    });
  }

  Future<void> _editBodyMetrics() async {
    final ageCtrl = TextEditingController(
      text: _draft.age != null ? '${_draft.age}' : '',
    );
    final heightCtrl = TextEditingController(
      text: _draft.heightCm != null ? _draft.heightCm!.toStringAsFixed(0) : '',
    );
    final weightCtrl = TextEditingController(
      text: _draft.weightKg != null ? _draft.weightKg!.toStringAsFixed(1) : '',
    );
    var gender = _draft.gender ?? 'Female';
    var activity = _draft.activityLevel ?? 'Moderate';

    final saved = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) {
        return StatefulBuilder(
          builder: (dlgCtx, setDlgState) {
            return AlertDialog(
              backgroundColor: AppColors.cream,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              title: Text(
                'Update body metrics',
                style: TextStyle(
                  color: AppColors.darkGreen,
                  fontSize: AppResponsive.font(dlgCtx, 16),
                  fontWeight: FontWeight.w800,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: ageCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Age (yrs)'),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: heightCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Height (cm)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: weightCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Weight (kg)',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: gender,
                      decoration: const InputDecoration(labelText: 'Gender'),
                      items: const ['Female', 'Male']
                          .map(
                            (e) => DropdownMenuItem(value: e, child: Text(e)),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setDlgState(() => gender = v);
                      },
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: activity,
                      decoration: const InputDecoration(
                        labelText: 'Activity level',
                      ),
                      items:
                          const [
                                'Sedentary',
                                'Light',
                                'Moderate',
                                'Active',
                                'Very active',
                              ]
                              .map(
                                (e) =>
                                    DropdownMenuItem(value: e, child: Text(e)),
                              )
                              .toList(),
                      onChanged: (v) {
                        if (v != null) setDlgState(() => activity = v);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dlgCtx).pop(false),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: AppColors.mutedGreen),
                  ),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dlgCtx).pop(true),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.green,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Apply'),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved == true && mounted) {
      setState(() {
        _draft = _draft.copyWith(
          age: int.tryParse(ageCtrl.text.trim()) ?? _draft.age,
          heightCm: double.tryParse(heightCtrl.text.trim()) ?? _draft.heightCm,
          weightKg: double.tryParse(weightCtrl.text.trim()) ?? _draft.weightKg,
          gender: gender,
          activityLevel: activity,
          clearCustomTargets: !_targetsEditedManually,
        );
        if (!_targetsEditedManually) _recalculateAutoTargets();
        _hasUnsavedChanges = true;
      });
    }
    ageCtrl.dispose();
    heightCtrl.dispose();
    weightCtrl.dispose();
  }

  Future<void> _editAllergies() async {
    final updated = await showMultiSelectChipDialog(
      context,
      title: 'Edit allergies',
      subtitle:
          'Select allergens to avoid. Allergy restrictions cannot be overridden by food preferences.',
      suggestions: _allergyOptions,
      initialSelected: _draft.activeAllergies.toList(),
      customHint: 'Add allergy (e.g. Mustard)',
    );
    if (updated == null || !mounted) return;
    setState(() {
      final cleanSet = updated.toSet();
      _draft = _draft.copyWith(
        allergies: cleanSet,
        noAllergies: cleanSet.isEmpty,
      );
      _hasUnsavedChanges = true;
    });
  }

  Future<void> _editTarget(
    String fieldKey,
    String label,
    String unit,
    int current,
  ) async {
    final (minV, maxV) = switch (fieldKey) {
      'calories' => (800, 6000),
      'protein' => (20, 400),
      'carbs' => (0, 800),
      'fat' => (10, 300),
      _ => (500, 6000),
    };
    final updated = await showDailyTargetEditDialog(
      context,
      label: label,
      unit: unit,
      initialValue: current,
      minValue: minV,
      maxValue: maxV,
    );
    if (updated == null || !mounted) return;
    setState(() {
      switch (fieldKey) {
        case 'calories':
          _calories = updated;
          break;
        case 'protein':
          _protein = updated;
          break;
        case 'carbs':
          _carbs = updated;
          break;
        case 'fat':
          _fat = updated;
          break;
        case 'water':
          _water = updated;
          break;
      }
      _targetsEditedManually = true;
      _hasUnsavedChanges = true;
    });
  }

  Future<void> _editExcludedIngredients() async {
    final updated = await showMultiSelectChipDialog(
      context,
      title: 'Allergies & foods to avoid',
      subtitle:
          'Choose ingredients to filter out from recommendations. Separate from allergies.',
      suggestions: _excludedSuggestions,
      initialSelected: _draft.excludedIngredients.toList(),
      customHint: 'Add ingredient to exclude',
    );
    if (updated == null || !mounted) return;
    setState(() {
      _draft = _draft.copyWith(excludedIngredients: updated.toSet());
      _hasUnsavedChanges = true;
    });
  }

  Future<void> _editLikedFoods() async {
    final updated = await showMultiSelectChipDialog(
      context,
      title: 'Foods you like',
      subtitle:
          'Choose favorite foods for Discover filters and AI suggestions.',
      suggestions: _foodSuggestions,
      initialSelected: _draft.favoriteFoods.toList(),
      customHint: 'Add a food you like',
      blockedItems: _draft.activeAllergies.toList(),
      // Only liked foods are checked with the AI (the name only).
      checkFood: FoodCheckCubit.maybeOf(context)?.check,
    );
    if (updated == null || !mounted) return;
    setState(() {
      _draft = _draft.copyWith(favoriteFoods: updated.toSet());
      _hasUnsavedChanges = true;
    });
  }

  void _saveChanges() {
    final finalCustomTargets = _targetsEditedManually
        ? NutritionTargets(
            calories: _calories,
            proteinGrams: _protein,
            carbsGrams: _carbs,
            fatGrams: _fat,
            waterMl: _water,
          )
        : null;

    final updated = _draft.copyWith(
      customTargets: finalCustomTargets,
      clearCustomTargets: !_targetsEditedManually,
    );

    try {
      context.read<OnboardingBloc>().add(OnboardingProfileUpdated(updated));
    } catch (_) {}

    AppToast.show(
      context,
      message: 'Goals & preferences updated.',
      type: AppToastType.success,
    );
    _goBack();
  }

  void _goBack() {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else {
      router?.goNamed('profile');
    }
  }

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final overlap = v(GoalsPreferencesScreen.cardOverlap);
    final selectedPattern = _draft.dietaryPreferences.isNotEmpty
        ? _draft.dietaryPreferences.first
        : 'No preference';
    final dietOptions = _dietOptions.contains(selectedPattern)
        ? _dietOptions
        : [selectedPattern, ..._dietOptions];
    final metricsSummary = _draft.weightKg != null
        ? '${_draft.age ?? '--'} yrs · '
              '${_draft.heightCm?.toStringAsFixed(0) ?? '--'} cm · '
              '${_draft.weightKg?.toStringAsFixed(1)} kg · '
              '${_draft.activityLevel ?? 'Moderate'}'
        : 'Your primary nutrition goal';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: AppOverlayScaffold(
        header: AppFlowHeader(
          title: 'Goals & dietary preferences.',
          subtitle: 'Shape your targets and food choices.',
          backLabel: 'Profile & Settings',
          bodyHeight: GoalsPreferencesScreen.headerHeight,
          titleMaxLines: 2,
          onBack: _goBack,
        ),
        foregrounds: const [ProfileFloatingNavBar()],
        body: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            0,
            AppOverlayScaffold.contentTop(
                  context,
                  GoalsPreferencesScreen.headerHeight,
                ) -
                overlap,
            0,
            AppFloatingNavigationBar.bottomOffset(context) + v(96),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The green header continues behind the top of the first card.
              Stack(
                children: [
                  Container(
                    height: overlap * 2,
                    decoration: BoxDecoration(
                      color: AppColors.green,
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(v(48)),
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(v(20), overlap, v(20), 0),
                    child: YourGoalCard(
                      goal: _draft.goal ?? 'Eat healthier',
                      metricsSummary: metricsSummary,
                      onEditGoal: _editGoal,
                      onEditMetrics: _editBodyMetrics,
                    ),
                  ),
                ],
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: v(20)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: v(16)),
                    AllergiesCard(
                      allergies: _draft.activeAllergies.toList(),
                      onEditAllergies: _editAllergies,
                    ),
                    SizedBox(height: v(16)),
                    YourDailyTargetsCard(
                      calories: _calories,
                      proteinGrams: _protein,
                      carbsGrams: _carbs,
                      fatGrams: _fat,
                      waterMl: _water,
                      isCustom: _targetsEditedManually,
                      explanation: NutritionTargetCalculator.explain(
                        _draft.copyWith(clearCustomTargets: true),
                      ),
                      onEditField: _editTarget,
                      onResetAuto: () => setState(() {
                        _targetsEditedManually = false;
                        _draft = _draft.copyWith(clearCustomTargets: true);
                        _recalculateAutoTargets();
                        _hasUnsavedChanges = true;
                      }),
                    ),
                    SizedBox(height: v(16)),
                    DietaryPatternCard(
                      selectedPattern: selectedPattern,
                      patterns: dietOptions,
                      onPatternChanged: (pattern) => setState(() {
                        _draft = _draft.copyWith(dietaryPreferences: {pattern});
                        _hasUnsavedChanges = true;
                      }),
                    ),
                    SizedBox(height: v(16)),
                    FoodPreferencesCard(
                      excludedIngredients: _draft.excludedIngredients.toList(),
                      likedFoods: _draft.favoriteFoods.toList(),
                      onEditExcluded: _editExcludedIngredients,
                      onEditLiked: _editLikedFoods,
                    ),
                    SizedBox(height: v(20)),
                    AppActionButton(
                      label: 'Save changes',
                      icon: Icons.check_rounded,
                      onPressed: _saveChanges,
                    ),
                    SizedBox(height: v(12)),
                    SizedBox(
                      height: v(52),
                      child: OutlinedButton(
                        onPressed: () {
                          if (_hasUnsavedChanges) {
                            setState(() => _loadDraftFrom(_savedBaseline));
                            return;
                          }
                          _goBack();
                        },
                        style: OutlinedButton.styleFrom(
                          backgroundColor: AppColors.cream,
                          foregroundColor: AppColors.darkGreen,
                          side: const BorderSide(color: AppColors.borderGreen),
                          shape: const StadiumBorder(),
                        ),
                        child: Text(
                          'Cancel',
                          style: TextStyle(
                            fontSize: AppResponsive.font(context, 16),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: v(12)),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _hasUnsavedChanges
                            ? 'Unsaved edits · Save to update Home & plans'
                            : 'Current saved settings · Save only after editing',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.mutedGreen,
                          fontSize: AppResponsive.font(context, 13),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
