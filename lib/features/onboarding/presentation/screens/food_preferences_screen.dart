import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_action_button.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../nutrition/presentation/cubit/food_check_cubit.dart';
import '../bloc/onboarding_bloc.dart';
import '../widgets/onboarding_widgets.dart';

/// Onboarding Step 3 of 5 matching Figma `NutriVision · Food Preferences` (`52:11271`).
class FoodPreferencesScreen extends StatelessWidget {
  const FoodPreferencesScreen({super.key});

  static const _baseFavorites = [
    'Oats',
    'Berries',
    'Salmon',
    'Rice',
    'Lentils',
  ];

  void _showAddFavoriteDialog(BuildContext context) {
    final ctrl = TextEditingController();
    final foodCheck = FoodCheckCubit.maybeOf(context);
    var checking = false;
    String? error;
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.cream,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text(
            'Add favorite food',
            style: TextStyle(
              color: AppColors.darkGreen,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            enabled: !checking,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'e.g. Avocado, Greek yogurt, Chickpeas',
              errorText: error,
              errorMaxLines: 3,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text(
                'Cancel',
                style: TextStyle(color: AppColors.mutedGreen),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.green),
              onPressed: checking
                  ? null
                  : () async {
                      final value = ctrl.text.trim();
                      if (value.isEmpty) {
                        AppToast.show(
                          dialogCtx,
                          message: 'Enter a food name first.',
                          type: AppToastType.warning,
                        );
                        return;
                      }
                      // The AI corrects the name (only the name is sent).
                      setDialogState(() {
                        checking = true;
                        error = null;
                      });
                      final result =
                          await foodCheck?.check(value) ??
                          FoodCheckResult(
                            FoodCheckOutcome.notChecked,
                            name: value,
                          );
                      if (!dialogCtx.mounted || !context.mounted) return;
                      if (!result.isFood) {
                        setDialogState(() {
                          checking = false;
                          error = result.notFoodMessage;
                        });
                        return;
                      }
                      _addFavorite(context, result.name);
                      Navigator.of(dialogCtx).pop();
                      if (result.couldNotCheck) {
                        AppToast.show(
                          context,
                          message: result.addedAsTypedMessage,
                          type: AppToastType.warning,
                        );
                      }
                    },
              child: Text(checking ? 'Checking…' : 'Add'),
            ),
          ],
        ),
      ),
    );
  }

  /// Selects [name] as a favorite, reusing the spelling of a listed food; a
  /// food that is already selected stays selected.
  void _addFavorite(BuildContext context, String name) {
    final bloc = context.read<OnboardingBloc>();
    final favorites = bloc.state.profile.favoriteFoods;
    final lower = name.toLowerCase();
    if (favorites.any((f) => f.toLowerCase() == lower)) return;
    final listed = _baseFavorites.firstWhere(
      (f) => f.toLowerCase() == lower,
      orElse: () => name,
    );
    bloc.add(FavoriteFoodToggled(listed));
  }

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      step: 3,
      totalSteps: 5,
      title: 'Food preferences',
      subtitle: 'A few favorites help us make this feel like you.',
      child: BlocBuilder<OnboardingBloc, OnboardingState>(
        builder: (context, state) {
          final mergedFavorites = <String>[
            ..._baseFavorites,
            ...state.profile.favoriteFoods.where(
              (f) => !_baseFavorites.contains(f),
            ),
          ];

          return OnboardingContent(
            children: [
              const OnboardingSectionLabel(
                title: 'Dietary pattern',
                subtitle: 'Choose one, or leave it open.',
              ),
              SizedBox(height: AppResponsive.value(context, 10)),
              OnboardingChoiceWrap(
                values: const [
                  'No preference',
                  'Flexitarian',
                  'Vegetarian',
                  'Vegan',
                  'Pescatarian',
                ],
                selected: state.profile.dietaryPreferences,
                onTap: (value) => context.read<OnboardingBloc>().add(
                  DietaryPreferenceToggled(value),
                ),
              ),
              SizedBox(height: AppResponsive.value(context, 19)),
              const OnboardingSectionLabel(
                title: 'Favorite foods',
                subtitle: 'Choose a few. You can add your own.',
              ),
              SizedBox(height: AppResponsive.value(context, 10)),
              OnboardingChoiceWrap(
                values: mergedFavorites,
                selected: state.profile.favoriteFoods,
                onTap: (value) => context.read<OnboardingBloc>().add(
                  FavoriteFoodToggled(value),
                ),
              ),
              SizedBox(height: AppResponsive.value(context, 8)),
              // Not in the Figma frame; styled as a chip to match it.
              Align(
                alignment: Alignment.centerLeft,
                child: OnboardingChoiceChip(
                  label: 'Add custom food',
                  selected: false,
                  leadingIcon: Icons.add_rounded,
                  onTap: () => _showAddFavoriteDialog(context),
                ),
              ),
              SizedBox(height: AppResponsive.value(context, 24)),
              const Spacer(),
              Text(
                'Optional. Skipping never clears allergy restrictions.',
                style: onboardingBodyStyle(context),
              ),
              SizedBox(height: AppResponsive.value(context, 13)),
              AppActionButton(
                label: 'Continue',
                onPressed: () => context.pushNamed('allergies'),
              ),
              OnboardingTextLink(
                label: 'Skip food preferences',
                onTap: () => context.pushNamed('allergies'),
              ),
            ],
          );
        },
      ),
    );
  }
}
