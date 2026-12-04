import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_action_button.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../domain/entities/nutrition_targets.dart';
import '../../domain/entities/onboarding_profile.dart';
import '../bloc/onboarding_bloc.dart';
import '../widgets/onboarding_widgets.dart';
import '../../domain/services/nutrition_target_calculator.dart';

/// Onboarding Step 5 of 5 matching Figma `NutriVision · Daily Targets & Finish` (`52:11105`).
class DailyTargetsScreen extends StatelessWidget {
  const DailyTargetsScreen({super.key});

  String _profileSummary(OnboardingProfile profile) {
    final parts = <String>[
      if (profile.age != null) '${profile.age} yrs',
      if (profile.heightCm != null) '${profile.heightCm!.round()} cm',
      if (profile.weightKg != null)
        '${profile.weightKg!.toStringAsFixed(profile.weightKg!.truncateToDouble() == profile.weightKg ? 0 : 1)} kg',
      if (profile.activityLevel != null) profile.activityLevel!,
    ];
    return parts.isEmpty
        ? 'Skipped · We’ll use typical values'
        : parts.join(' · ');
  }

  String _preferencesSummary(OnboardingProfile profile) {
    final diets = profile.dietaryPreferences
        .where((e) => e != 'No preference')
        .toList();
    final foods = profile.favoriteFoods.toList();
    if (diets.isEmpty && foods.isEmpty) {
      return 'No diet or favorite foods chosen';
    }
    return [
      if (diets.isNotEmpty) diets.join(', '),
      if (foods.isNotEmpty) foods.join(', '),
    ].join(' · ');
  }

  void _openEditTargetsSheet(
    BuildContext context,
    NutritionTargets currentTargets,
  ) {
    final calCtrl = TextEditingController(
      text: currentTargets.calories.toString(),
    );
    final protCtrl = TextEditingController(
      text: currentTargets.proteinGrams.toString(),
    );
    final carbsCtrl = TextEditingController(
      text: currentTargets.carbsGrams.toString(),
    );
    final fatCtrl = TextEditingController(
      text: currentTargets.fatGrams.toString(),
    );
    final waterCtrl = TextEditingController(
      text: currentTargets.waterMl.toString(),
    );

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            AppResponsive.value(sheetCtx, 20),
            AppResponsive.value(sheetCtx, 20),
            AppResponsive.value(sheetCtx, 20),
            MediaQuery.viewInsetsOf(sheetCtx).bottom +
                AppResponsive.value(sheetCtx, 24),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Customize daily targets',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.darkGreen,
                          fontSize: AppResponsive.font(sheetCtx, 18),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        context.read<OnboardingBloc>().add(
                          const CustomTargetsUpdated(null),
                        );
                        Navigator.of(sheetCtx).pop();
                        AppToast.show(
                          context,
                          message: 'Restored calculated recommendations.',
                          type: AppToastType.info,
                        );
                      },
                      child: const Text('Reset auto'),
                    ),
                  ],
                ),
                SizedBox(height: AppResponsive.value(sheetCtx, 10)),
                _TargetField(label: 'Daily calories (kcal)', ctrl: calCtrl),
                SizedBox(height: AppResponsive.value(sheetCtx, 10)),
                Row(
                  children: [
                    Expanded(
                      child: _TargetField(label: 'Protein (g)', ctrl: protCtrl),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _TargetField(label: 'Carbs (g)', ctrl: carbsCtrl),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _TargetField(label: 'Fat (g)', ctrl: fatCtrl),
                    ),
                  ],
                ),
                SizedBox(height: AppResponsive.value(sheetCtx, 10)),
                _TargetField(label: 'Water target (ml)', ctrl: waterCtrl),
                SizedBox(height: AppResponsive.value(sheetCtx, 18)),
                AppActionButton(
                  label: 'Apply custom targets',
                  onPressed: () {
                    final cal = int.tryParse(calCtrl.text.trim());
                    final p = int.tryParse(protCtrl.text.trim());
                    final c = int.tryParse(carbsCtrl.text.trim());
                    final f = int.tryParse(fatCtrl.text.trim());
                    final w = int.tryParse(waterCtrl.text.trim());
                    if (cal == null ||
                        cal < 1000 ||
                        cal > 6000 ||
                        p == null ||
                        p < 20 ||
                        c == null ||
                        c < 20 ||
                        f == null ||
                        f < 10 ||
                        w == null ||
                        w < 1000) {
                      AppToast.show(
                        sheetCtx,
                        message: 'Please enter valid realistic target values.',
                        type: AppToastType.warning,
                      );
                      return;
                    }
                    context.read<OnboardingBloc>().add(
                      CustomTargetsUpdated(
                        NutritionTargets(
                          calories: cal,
                          proteinGrams: p,
                          carbsGrams: c,
                          fatGrams: f,
                          waterMl: w,
                          isCustomOverride: true,
                        ),
                      ),
                    );
                    Navigator.of(sheetCtx).pop();
                    AppToast.show(
                      context,
                      message: 'Daily targets updated.',
                      type: AppToastType.success,
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      step: 5,
      totalSteps: 5,
      title: 'Daily targets & finish',
      subtitle: 'Review your choices and calculated daily nutrition targets.',
      child: BlocListener<OnboardingBloc, OnboardingState>(
        listener: (context, state) {
          if (state.status == OnboardingStatus.completed) {
            AppToast.show(
              context,
              message: 'Your preferences and daily targets are ready!',
              type: AppToastType.success,
            );
            context.go('/splash?destination=home');
          } else if (state.status == OnboardingStatus.failure) {
            AppToast.show(
              context,
              message: state.message ?? 'Unable to save setup.',
              type: AppToastType.error,
            );
          }
        },
        child: BlocBuilder<OnboardingBloc, OnboardingState>(
          builder: (context, state) {
            final profile = state.profile;
            final targets = state.targets;
            final allergenLabel = profile.noAllergies
                ? 'None selected'
                : (profile.allergies.isEmpty
                      ? 'None selected'
                      : profile.allergies.join(', '));

            return OnboardingContent(
              children: [
                // Goal & preference review card
                Container(
                  padding: EdgeInsets.all(AppResponsive.value(context, 16)),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.softGreen),
                  ),
                  child: Column(
                    children: [
                      _ReviewRow(
                        label: 'Primary goal',
                        value: profile.goal ?? 'Eat healthier',
                        onEdit: () => context.pushNamed('onboarding-goal'),
                      ),
                      const Divider(height: 20, color: AppColors.softGreen),
                      _ReviewRow(
                        label: 'Your profile',
                        value: _profileSummary(profile),
                        onEdit: () => context.pushNamed('onboarding-profile'),
                      ),
                      const Divider(height: 20, color: AppColors.softGreen),
                      _ReviewRow(
                        label: 'Food preferences',
                        value: _preferencesSummary(profile),
                        onEdit: () => context.pushNamed('food-preferences'),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: AppResponsive.value(context, 14)),
                // Allergy and exclusion review card
                Container(
                  padding: EdgeInsets.all(AppResponsive.value(context, 16)),
                  decoration: BoxDecoration(
                    color: AppColors.yellow,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.shield_outlined,
                            color: AppColors.green,
                            size: AppResponsive.value(context, 18),
                          ),
                          SizedBox(width: AppResponsive.value(context, 7)),
                          Expanded(
                            child: Text(
                              'Safety & allergy exclusions',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.darkGreen,
                                fontSize: AppResponsive.font(context, 13.5),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: AppResponsive.value(context, 8)),
                      _ReviewRow(
                        label: 'Allergies & foods to avoid',
                        value: allergenLabel,
                        onEdit: () => context.pushNamed('allergies'),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: AppResponsive.value(context, 14)),
                // Daily nutrition targets card
                Container(
                  padding: EdgeInsets.all(AppResponsive.value(context, 16)),
                  decoration: BoxDecoration(
                    color: AppColors.softGreen,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'Daily nutrition targets',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.darkGreen,
                                fontSize: AppResponsive.font(context, 15),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          SizedBox(width: AppResponsive.value(context, 8)),
                          TextButton(
                            onPressed: () =>
                                _openEditTargetsSheet(context, targets),
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.green,
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              'Edit targets',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: AppResponsive.value(context, 6)),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: AppResponsive.value(context, 10),
                          vertical: AppResponsive.value(context, 4),
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(100),
                        ),
                        child: Text(
                          targets.isCustomOverride
                              ? 'Your own targets'
                              : targets.isPersonalizedFromMetrics
                              ? 'Calculated from your profile'
                              : 'Based on typical values',
                          style: TextStyle(
                            color: AppColors.green,
                            fontSize: AppResponsive.font(context, 10.5),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      // How the calories were worked out (owner review,
                      // 2026-12-04), so the number is not a mystery.
                      if (NutritionTargetCalculator.explain(profile)
                          case final why?) ...[
                        SizedBox(height: AppResponsive.value(context, 8)),
                        Text(
                          why,
                          style: TextStyle(
                            color: AppColors.mutedGreen,
                            fontSize: AppResponsive.font(context, 12),
                            height: 1.35,
                          ),
                        ),
                      ],
                      SizedBox(height: AppResponsive.value(context, 12)),
                      Row(
                        children: [
                          Expanded(
                            child: _TargetTile(
                              label: 'Calories',
                              value: '${targets.calories} kcal',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _TargetTile(
                              label: 'Protein',
                              value: '${targets.proteinGrams} g',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _TargetTile(
                              label: 'Carbs',
                              value: '${targets.carbsGrams} g',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _TargetTile(
                              label: 'Fat',
                              value: '${targets.fatGrams} g',
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: AppResponsive.value(context, 10)),
                      Text(
                        'Hydration goal: ${targets.waterMl} ml/day · You can adjust any target later in Profile & Settings.',
                        style: onboardingBodyStyle(context),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: AppResponsive.value(context, 16)),
                const Spacer(),
                Text(
                  'Ready to personalize your Home, Diary, Meal Plan & Insights.',
                  textAlign: TextAlign.center,
                  style: onboardingBodyStyle(context),
                ),
                SizedBox(height: AppResponsive.value(context, 10)),
                AppActionButton(
                  label: 'Save & go to Home',
                  onPressed: state.status == OnboardingStatus.saving
                      ? null
                      : () => context.read<OnboardingBloc>().add(
                          const OnboardingCompleted(),
                        ),
                ),
                SizedBox(height: AppResponsive.value(context, 12)),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({
    required this.label,
    required this.value,
    required this.onEdit,
  });

  final String label;
  final String value;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: AppColors.mutedGreen,
                  fontSize: AppResponsive.font(context, 11),
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: AppResponsive.value(context, 2)),
              Text(
                value,
                style: TextStyle(
                  color: AppColors.darkGreen,
                  fontSize: AppResponsive.font(context, 13.5),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        TextButton(
          onPressed: onEdit,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.green,
            minimumSize: Size.zero,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text(
            'Edit',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _TargetTile extends StatelessWidget {
  const _TargetTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        vertical: AppResponsive.value(context, 8),
        horizontal: AppResponsive.value(context, 6),
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 12.5),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 2)),
          Text(
            label,
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 10),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _TargetField extends StatelessWidget {
  const _TargetField({required this.label, required this.ctrl});

  final String label;
  final TextEditingController ctrl;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: AppColors.darkGreen,
            fontSize: AppResponsive.font(context, 11.5),
            fontWeight: FontWeight.w700,
          ),
        ),
        SizedBox(height: AppResponsive.value(context, 4)),
        TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ],
    );
  }
}
