import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_action_button.dart';
import '../../../../core/widgets/app_toast.dart';
import '../bloc/onboarding_bloc.dart';
import '../widgets/onboarding_widgets.dart';

/// Onboarding Step 4 of 5 matching Figma `NutriVision · Allergies & Restrictions` (`52:11184`).
class AllergiesScreen extends StatelessWidget {
  const AllergiesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      step: 4,
      totalSteps: 5,
      title: 'Allergies',
      subtitle: 'Tell us what to leave out. These aren’t food dislikes.',
      child: BlocListener<OnboardingBloc, OnboardingState>(
        listener: (context, state) {
          if (state.status == OnboardingStatus.failure) {
            AppToast.show(
              context,
              message: state.message ?? 'Unable to save restrictions.',
              type: AppToastType.error,
            );
          }
        },
        child: BlocBuilder<OnboardingBloc, OnboardingState>(
          builder: (context, state) => OnboardingContent(
            children: [
              const OnboardingSectionLabel(
                title: 'Common allergens',
                subtitle: 'Select all that apply, or select None.',
              ),
              SizedBox(height: AppResponsive.value(context, 10)),
              OnboardingChoiceWrap(
                values: const [
                  'Peanuts',
                  'Tree nuts',
                  'Milk',
                  'Eggs',
                  'Wheat',
                  'Soy',
                  'Fish',
                  'Shellfish',
                  'Sesame',
                ],
                selected: state.profile.noAllergies
                    ? const {}
                    : state.profile.allergies,
                onTap: (value) =>
                    context.read<OnboardingBloc>().add(AllergyToggled(value)),
              ),
              SizedBox(height: AppResponsive.value(context, 10)),
              // Figma: "None" sits on its own row with the explanation.
              Row(
                children: [
                  OnboardingChoiceChip(
                    label: 'None',
                    selected: state.profile.noAllergies,
                    onTap: () => context.read<OnboardingBloc>().add(
                      const AllergyToggled('None'),
                    ),
                  ),
                  SizedBox(width: AppResponsive.value(context, 11)),
                  Expanded(
                    child: Text(
                      'Choosing None clears the allergen selections above.',
                      style: onboardingBodyStyle(
                        context,
                      ).copyWith(fontSize: AppResponsive.font(context, 11)),
                    ),
                  ),
                ],
              ),
              SizedBox(height: AppResponsive.value(context, 18)),
              const OnboardingSafetyNotice(),
              SizedBox(height: AppResponsive.value(context, 24)),
              const Spacer(),
              Text(
                state.profile.noAllergies
                    ? 'Saved: no food allergies'
                    : state.profile.allergies.isEmpty
                    ? 'No restrictions selected · tap Continue to review targets'
                    : 'Saved exclusions: ${state.profile.allergies.join(', ')}',
                style: onboardingBodyStyle(context),
              ),
              SizedBox(height: AppResponsive.value(context, 13)),
              AppActionButton(
                label: 'Continue to daily targets',
                onPressed: () {
                  context.read<OnboardingBloc>().add(
                    const OnboardingDraftSaveRequested(),
                  );
                  context.pushNamed('daily-targets');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
