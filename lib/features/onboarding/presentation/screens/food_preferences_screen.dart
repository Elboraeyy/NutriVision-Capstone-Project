import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_action_button.dart';
import '../../../../core/widgets/app_toast.dart';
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
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.cream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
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
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: 'e.g. Avocado, Greek yogurt, Chickpeas',
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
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
            onPressed: () {
              final value = ctrl.text.trim();
              if (value.isEmpty) {
                AppToast.show(
                  dialogCtx,
                  message: 'Enter a food name first.',
                  type: AppToastType.warning,
                );
                return;
              }
              context.read<OnboardingBloc>().add(FavoriteFoodToggled(value));
              Navigator.of(dialogCtx).pop();
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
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
              SizedBox(height: AppResponsive.value(context, 7)),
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
              SizedBox(height: AppResponsive.value(context, 17)),
              const OnboardingSectionLabel(
                title: 'Favorite foods',
                subtitle: 'Choose a few. You can add your own.',
              ),
              SizedBox(height: AppResponsive.value(context, 7)),
              OnboardingChoiceWrap(
                values: mergedFavorites,
                selected: state.profile.favoriteFoods,
                onTap: (value) => context.read<OnboardingBloc>().add(
                  FavoriteFoodToggled(value),
                ),
              ),
              SizedBox(height: AppResponsive.value(context, 10)),
              Align(
                alignment: Alignment.centerLeft,
                child: ActionChip(
                  avatar: const Icon(
                    Icons.add_rounded,
                    size: 16,
                    color: AppColors.green,
                  ),
                  label: Text(
                    'Add custom food',
                    style: TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: AppResponsive.font(context, 12),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: AppColors.borderGreen),
                  onPressed: () => _showAddFavoriteDialog(context),
                ),
              ),
              const Spacer(),
              Text(
                'Optional. Skipping never clears allergy restrictions.',
                textAlign: TextAlign.center,
                style: onboardingBodyStyle(context),
              ),
              SizedBox(height: AppResponsive.value(context, 10)),
              AppActionButton(
                label: 'Continue',
                onPressed: () => context.pushNamed('allergies'),
              ),
              SizedBox(height: AppResponsive.value(context, 12)),
              OnboardingTextLink(
                label: 'Skip food preferences',
                onTap: () => context.pushNamed('allergies'),
              ),
              SizedBox(height: AppResponsive.value(context, 9)),
            ],
          );
        },
      ),
    );
  }
}
