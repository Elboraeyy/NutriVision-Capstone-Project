import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_action_button.dart';
import '../../../../core/widgets/app_toast.dart';
import '../bloc/onboarding_bloc.dart';
import '../widgets/onboarding_widgets.dart';

/// Onboarding Step 2 of 5 matching Figma `NutriVision · Your Profile` (`52:11360`).
class YourProfileScreen extends StatefulWidget {
  const YourProfileScreen({super.key});

  @override
  State<YourProfileScreen> createState() => _YourProfileScreenState();
}

class _YourProfileScreenState extends State<YourProfileScreen> {
  static const _genderOptions = ['Female', 'Male', 'Other'];
  static const _activityOptions = [
    'Sedentary',
    'Lightly active',
    'Moderately active',
    'Very active',
  ];

  late final TextEditingController _ageController;
  late final TextEditingController _heightController;
  late final TextEditingController _weightController;
  String? _selectedGender;
  String? _selectedActivity;

  @override
  void initState() {
    super.initState();
    final profile = context.read<OnboardingBloc>().state.profile;
    _ageController = TextEditingController(text: profile.age?.toString() ?? '');
    _heightController = TextEditingController(
      text: profile.heightCm != null
          ? profile.heightCm!.round().toString()
          : '',
    );
    _weightController = TextEditingController(
      text: profile.weightKg != null
          ? profile.weightKg!.toStringAsFixed(
              profile.weightKg!.truncateToDouble() == profile.weightKg ? 0 : 1,
            )
          : '',
    );
    _selectedGender = profile.gender;
    _selectedActivity = profile.activityLevel;
  }

  @override
  void dispose() {
    _ageController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  void _saveAndContinue() {
    final ageText = _ageController.text.trim();
    final heightText = _heightController.text.trim();
    final weightText = _weightController.text.trim();

    int? age;
    if (ageText.isNotEmpty) {
      age = int.tryParse(ageText);
      if (age == null || age < 13 || age > 110) {
        AppToast.show(
          context,
          message: 'Please enter an age between 13 and 110, or leave blank.',
          type: AppToastType.warning,
        );
        return;
      }
    }

    double? heightCm;
    if (heightText.isNotEmpty) {
      heightCm = double.tryParse(heightText);
      if (heightCm == null || heightCm < 90 || heightCm > 250) {
        AppToast.show(
          context,
          message: 'Height should be between 90 and 250 cm.',
          type: AppToastType.warning,
        );
        return;
      }
    }

    double? weightKg;
    if (weightText.isNotEmpty) {
      weightKg = double.tryParse(weightText);
      if (weightKg == null || weightKg < 25 || weightKg > 300) {
        AppToast.show(
          context,
          message: 'Weight should be between 25 and 300 kg.',
          type: AppToastType.warning,
        );
        return;
      }
    }

    context.read<OnboardingBloc>().add(
      ProfileMetricsUpdated(
        age: age,
        heightCm: heightCm,
        weightKg: weightKg,
        gender: _selectedGender,
        activityLevel: _selectedActivity,
      ),
    );
    context.pushNamed('food-preferences');
  }

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      step: 2,
      totalSteps: 5,
      title: 'Your profile',
      subtitle: 'Optional details sharpen calorie and macro accuracy.',
      child: OnboardingContent(
        children: [
          Container(
            padding: EdgeInsets.all(AppResponsive.value(context, 14)),
            decoration: BoxDecoration(
              color: AppColors.yellow,
              borderRadius: BorderRadius.circular(
                AppResponsive.value(context, 18),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.auto_graph_rounded,
                      color: AppColors.green,
                      size: AppResponsive.value(context, 18),
                    ),
                    SizedBox(width: AppResponsive.value(context, 7)),
                    Expanded(
                      child: Text(
                        'Personalized daily targets',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.darkGreen,
                          fontSize: AppResponsive.font(context, 13),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: AppResponsive.value(context, 6)),
                Text(
                  'Share what you’re comfortable with. Skipping falls back cleanly to balanced adult reference baselines.',
                  style: onboardingBodyStyle(context),
                ),
              ],
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 10)),
          _ProfileNumberField(
            label: 'Age (years)',
            hint: 'e.g. 26',
            controller: _ageController,
          ),
          SizedBox(height: AppResponsive.value(context, 8)),
          Row(
            children: [
              Expanded(
                child: _ProfileNumberField(
                  label: 'Height (cm)',
                  hint: 'e.g. 174',
                  controller: _heightController,
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 10)),
              Expanded(
                child: _ProfileNumberField(
                  label: 'Weight (kg)',
                  hint: 'e.g. 70',
                  controller: _weightController,
                  allowDecimal: true,
                ),
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 10)),
          const OnboardingSectionLabel(
            title: 'Gender',
            subtitle: 'Used only for resting calorie calculations.',
          ),
          SizedBox(height: AppResponsive.value(context, 6)),
          OnboardingChoiceWrap(
            values: _genderOptions,
            selected: _selectedGender != null ? {_selectedGender!} : const {},
            onTap: (value) {
              setState(() {
                _selectedGender = _selectedGender == value ? null : value;
              });
            },
          ),
          SizedBox(height: AppResponsive.value(context, 10)),
          const OnboardingSectionLabel(
            title: 'Activity level',
            subtitle: 'Select the pace that matches your usual week.',
          ),
          SizedBox(height: AppResponsive.value(context, 6)),
          OnboardingChoiceWrap(
            values: _activityOptions,
            selected: _selectedActivity != null
                ? {_selectedActivity!}
                : const {},
            onTap: (value) {
              setState(() {
                _selectedActivity = _selectedActivity == value ? null : value;
              });
            },
          ),
          SizedBox(height: AppResponsive.value(context, 12)),
          const Spacer(),
          Text(
            'Optional · Everything stays private and editable in Profile.',
            textAlign: TextAlign.center,
            style: onboardingBodyStyle(context),
          ),
          SizedBox(height: AppResponsive.value(context, 8)),
          AppActionButton(label: 'Continue', onPressed: _saveAndContinue),
          SizedBox(height: AppResponsive.value(context, 10)),
          OnboardingTextLink(
            label: 'Skip profile details',
            onTap: () => context.pushNamed('food-preferences'),
          ),
          SizedBox(height: AppResponsive.value(context, 6)),
        ],
      ),
    );
  }
}

class _ProfileNumberField extends StatelessWidget {
  const _ProfileNumberField({
    required this.label,
    required this.hint,
    required this.controller,
    this.allowDecimal = false,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final bool allowDecimal;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: AppColors.darkGreen,
            fontSize: AppResponsive.font(context, 12),
            fontWeight: FontWeight.w700,
          ),
        ),
        SizedBox(height: AppResponsive.value(context, 5)),
        TextField(
          controller: controller,
          keyboardType: TextInputType.numberWithOptions(decimal: allowDecimal),
          style: TextStyle(
            color: AppColors.darkGreen,
            fontSize: AppResponsive.font(context, 14),
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 13),
            ),
            filled: true,
            fillColor: Colors.white,
            contentPadding: EdgeInsets.symmetric(
              horizontal: AppResponsive.value(context, 14),
              vertical: AppResponsive.value(context, 12),
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.borderGreen),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.borderGreen),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.green, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}
