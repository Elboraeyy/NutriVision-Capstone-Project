import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../onboarding/domain/entities/nutrition_targets.dart';
import '../../../onboarding/domain/entities/onboarding_profile.dart';
import '../../../onboarding/domain/services/nutrition_target_calculator.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';
import '../widgets/goals_preferences_widgets.dart';
import '../widgets/profile_widgets.dart';

/// Goals & Dietary Preferences editor screen matching Figma node 185:5174.
class GoalsPreferencesScreen extends StatefulWidget {
  const GoalsPreferencesScreen({super.key});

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
      title: 'Excluded ingredients',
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
    if (context.canPop()) {
      context.pop();
    } else {
      context.goNamed('profile');
    }
  }

  @override
  Widget build(BuildContext context) {
    final headerHeight = AppOverlayScaffold.contentTop(
      context,
      GoalsDietaryHeader.baseHeight,
    );
    final overlap = AppResponsive.value(
      context,
      GoalsDietaryHeader.overlapDepth,
    );

    final selectedPattern = _draft.dietaryPreferences.isNotEmpty
        ? _draft.dietaryPreferences.first
        : 'No preference';
    final dietOptions = _dietOptions.contains(selectedPattern)
        ? _dietOptions
        : [selectedPattern, ..._dietOptions];

    final metricsSummary = _draft.weightKg != null
        ? '${_draft.age ?? '--'} yrs · ${_draft.heightCm?.toStringAsFixed(0) ?? '--'} cm · ${_draft.weightKg?.toStringAsFixed(1)} kg · ${_draft.activityLevel ?? 'Moderate'}'
        : 'Your primary nutrition goal';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: AppOverlayScaffold(
        header: GoalsDietaryHeader(
          onBack: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.goNamed('profile');
            }
          },
        ),
        foregrounds: const [ProfileFloatingNavBar()],
        body: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            0,
            headerHeight - overlap,
            0,
            AppResponsive.value(context, 115),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top curved green continuation behind the overlapping YourGoalCard
              Stack(
                children: [
                  Container(
                    height: overlap * 2,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: AppColors.green,
                      borderRadius: BorderRadius.only(
                        bottomLeft: Radius.circular(
                          AppResponsive.value(context, 38),
                        ),
                        bottomRight: Radius.circular(
                          AppResponsive.value(context, 38),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      AppResponsive.value(context, 20),
                      overlap,
                      AppResponsive.value(context, 20),
                      0,
                    ),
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
                padding: EdgeInsets.symmetric(
                  horizontal: AppResponsive.value(context, 20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: AppResponsive.value(context, 16)),
                    AllergiesCard(
                      allergies: _draft.activeAllergies.toList(),
                      onEditAllergies: _editAllergies,
                    ),
                    SizedBox(height: AppResponsive.value(context, 16)),
                    YourDailyTargetsCard(
                      calories: _calories,
                      proteinGrams: _protein,
                      carbsGrams: _carbs,
                      fatGrams: _fat,
                      waterMl: _water,
                      isCustom: _targetsEditedManually,
                      onEditField: _editTarget,
                      onResetAuto: () {
                        setState(() {
                          _targetsEditedManually = false;
                          _draft = _draft.copyWith(clearCustomTargets: true);
                          _recalculateAutoTargets();
                          _hasUnsavedChanges = true;
                        });
                      },
                    ),
                    SizedBox(height: AppResponsive.value(context, 16)),
                    DietaryPatternCard(
                      selectedPattern: selectedPattern,
                      patterns: dietOptions,
                      onPatternChanged: (pattern) {
                        setState(() {
                          _draft = _draft.copyWith(
                            dietaryPreferences: {pattern},
                          );
                          _hasUnsavedChanges = true;
                        });
                      },
                    ),
                    SizedBox(height: AppResponsive.value(context, 16)),
                    FoodPreferencesCard(
                      excludedIngredients: _draft.excludedIngredients.toList(),
                      likedFoods: _draft.favoriteFoods.toList(),
                      onEditExcluded: _editExcludedIngredients,
                      onEditLiked: _editLikedFoods,
                    ),
                    SizedBox(height: AppResponsive.value(context, 20)),
                    SizedBox(
                      height: AppResponsive.value(context, 54),
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _saveChanges,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.green,
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.symmetric(
                            horizontal: AppResponsive.value(context, 20),
                          ),
                          shape: const StadiumBorder(),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Save changes',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: AppResponsive.font(context, 15),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Container(
                              width: AppResponsive.value(context, 30),
                              height: AppResponsive.value(context, 30),
                              decoration: const BoxDecoration(
                                color: AppColors.lime,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.check_rounded,
                                color: AppColors.darkGreen,
                                size: AppResponsive.value(context, 18),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: AppResponsive.value(context, 10)),
                    SizedBox(
                      height: AppResponsive.value(context, 50),
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () {
                          if (_hasUnsavedChanges) {
                            setState(() => _loadDraftFrom(_savedBaseline));
                            return;
                          }
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.goNamed('profile');
                          }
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
                            fontSize: AppResponsive.font(context, 14),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: AppResponsive.value(context, 10)),
                    Text(
                      _hasUnsavedChanges
                          ? 'Unsaved edits · Tap Save changes to update Home & Plans'
                          : 'Current saved settings · Save after editing',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.mutedGreen,
                        fontSize: AppResponsive.font(context, 11),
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
