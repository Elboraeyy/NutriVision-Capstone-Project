import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/utils/allergens.dart';
import '../../../../core/widgets/app_action_button.dart';
import '../../../../core/widgets/app_toast.dart';
import '../bloc/onboarding_bloc.dart';
import '../widgets/onboarding_widgets.dart';

/// Onboarding Step 4 of 5 matching Figma `NutriVision · Allergies & Restrictions` (`52:11184`).
class AllergiesScreen extends StatelessWidget {
  const AllergiesScreen({super.key});

  static const _listed = [
    'Peanuts',
    'Tree nuts',
    'Milk',
    'Eggs',
    'Wheat',
    'Soy',
    'Fish',
    'Shellfish',
    'Sesame',
  ];

  /// Longest allergy name a user can add.
  static const maxAllergyLength = 40;

  /// Allergies the user added that are not in [_listed].
  static List<String> _added(Set<String> allergies) => [
    for (final a in allergies)
      if (!_listed.any((l) => l.toLowerCase() == a.toLowerCase())) a,
  ];

  /// The label to select for a typed [name]: a listed chip when it names
  /// the same allergen ("dairy" is Milk, "gluten" is Wheat), an allergy
  /// already added, or the name with a capital first letter.
  static String _labelFor(String name, Set<String> allergies) {
    final canonical = Allergens.canonicalOf(name).toLowerCase();
    for (final label in [..._listed, ...allergies]) {
      if (Allergens.canonicalOf(label).toLowerCase() == canonical) {
        return label;
      }
    }
    return name[0].toUpperCase() + name.substring(1);
  }

  /// Asks for an allergy that is not listed and selects it (owner request,
  /// 2026-12-03). It stays on the device and in the profile; it is never
  /// sent to the AI.
  Future<void> _showAddAllergyDialog(BuildContext context) async {
    final bloc = context.read<OnboardingBloc>();
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _AddAllergyDialog(),
    );
    if (name == null) return;
    final allergies = bloc.state.profile.noAllergies
        ? const <String>{}
        : bloc.state.profile.allergies;
    final label = _labelFor(name, allergies);
    // An allergy already selected stays selected.
    if (!allergies.contains(label)) bloc.add(AllergyToggled(label));
  }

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
                values: [
                  ..._listed,
                  if (!state.profile.noAllergies)
                    ..._added(state.profile.allergies),
                ],
                selected: state.profile.noAllergies
                    ? const {}
                    : state.profile.allergies,
                onTap: (value) =>
                    context.read<OnboardingBloc>().add(AllergyToggled(value)),
              ),
              SizedBox(height: AppResponsive.value(context, 8)),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OnboardingChoiceChip(
                  label: 'Add allergy',
                  selected: false,
                  leadingIcon: Icons.add_rounded,
                  onTap: () => _showAddAllergyDialog(context),
                ),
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

/// Dialog that returns a trimmed allergy name, or null when cancelled.
class _AddAllergyDialog extends StatefulWidget {
  const _AddAllergyDialog();

  @override
  State<_AddAllergyDialog> createState() => _AddAllergyDialogState();
}

class _AddAllergyDialogState extends State<_AddAllergyDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter an allergy first.');
      return;
    }
    if (name.length > AllergiesScreen.maxAllergyLength) {
      setState(
        () => _error =
            'Use ${AllergiesScreen.maxAllergyLength} characters or fewer.',
      );
      return;
    }
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.cream,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: const Text(
        'Add allergy',
        style: TextStyle(
          color: AppColors.darkGreen,
          fontWeight: FontWeight.w800,
        ),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          hintText: 'e.g. Mustard, Kiwi, Celery',
          errorText: _error,
          errorMaxLines: 3,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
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
          style: FilledButton.styleFrom(backgroundColor: AppColors.green),
          onPressed: _submit,
          child: const Text('Add'),
        ),
      ],
    );
  }
}
