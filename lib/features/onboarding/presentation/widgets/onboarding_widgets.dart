import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_green_header.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../auth/presentation/bloc/auth_session_bloc.dart';
import '../../../profile/presentation/widgets/sign_out_dialog.dart';

/// Shared onboarding page: green header with step progress over a
/// scrollable body (Figma Your Goal / Food Preferences / Allergies).
class OnboardingScaffold extends StatelessWidget {
  const OnboardingScaffold({
    super.key,
    required this.step,
    this.totalSteps = 5,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final int step;
  final int totalSteps;
  final String title;
  final String subtitle;
  final Widget child;

  /// The first page of the setup for a signed-in user has nothing behind
  /// it: the auth screens were replaced once the account existed.
  static bool _isSignedInRoot(BuildContext context) =>
      !context.canPop() &&
      context.read<AuthSessionBloc>().state.status ==
          AuthSessionStatus.signedIn;

  /// Back from a later step returns to the previous one. From the first
  /// step a signed-in user is asked before leaving the setup, because
  /// leaving signs them out (owner report, 2026-12-03).
  static Future<void> _goBack(BuildContext context) async {
    if (context.canPop()) {
      context.pop();
      return;
    }
    if (!_isSignedInRoot(context)) {
      context.go('/welcome');
      return;
    }
    final bloc = context.read<AuthSessionBloc>();
    final confirmed = await showSignOutConfirmationDialog(context);
    if (confirmed == true) bloc.add(const SignOutRequested());
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: BlocListener<AuthSessionBloc, AuthSessionState>(
        // Only the visible step reacts to the sign-out it asked for.
        listenWhen: (previous, current) =>
            (ModalRoute.of(context)?.isCurrent ?? true) &&
            ((previous.status != current.status &&
                    current.status == AuthSessionStatus.signedOut &&
                    current.signOutReason == AuthSignOutReason.userRequested) ||
                (current.message == AuthSessionBloc.signOutFailedMessage &&
                    previous.message != current.message)),
        listener: (context, state) {
          if (state.message == AuthSessionBloc.signOutFailedMessage) {
            AppToast.show(
              context,
              message: state.message!,
              type: AppToastType.error,
            );
            return;
          }
          final unsynced =
              state.message == AuthSessionBloc.unsyncedChangesMessage;
          AppToast.show(
            context,
            message: unsynced ? state.message! : 'You have been logged out.',
            type: unsynced ? AppToastType.warning : AppToastType.success,
          );
          context.go('/welcome');
        },
        // The system back gesture asks the same question instead of
        // closing the app.
        child: PopScope(
          canPop: !_isSignedInRoot(context),
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _goBack(context);
          },
          child: AppOverlayScaffold(
            header: OnboardingHeader(
              step: step,
              totalSteps: totalSteps,
              title: title,
              subtitle: subtitle,
              onBack: () => _goBack(context),
            ),
            body: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: AppResponsive.value(context, 20),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Figma onboarding header: back action, "STEP n OF m" with the segmented
/// progress bar, then a left-aligned title and subtitle.
class OnboardingHeader extends StatelessWidget {
  const OnboardingHeader({
    super.key,
    required this.step,
    this.totalSteps = 5,
    required this.title,
    required this.subtitle,
    required this.onBack,
  });

  /// Header body height below the status bar.
  static const double height = 192;

  final int step;
  final int totalSteps;
  final String title;
  final String subtitle;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return AppGreenHeader(
      title: title,
      subtitle: subtitle,
      eyebrow: 'STEP $step OF $totalSteps',
      eyebrowTrailing: OnboardingProgressBar(
        step: step,
        totalSteps: totalSteps,
      ),
      onBack: onBack,
      height: height,
      // Same placement as the auth headers: eyebrow / title / subtitle
      // centres at 99 / 134 / 169 on the 390 reference.
      alignment: const Alignment(-1, -.88),
      maxTextScale: 1.15,
      horizontalPadding: 20,
      subtitleSize: 12.5,
      eyebrowGap: 12,
      subtitleGap: 11.5,
    );
  }
}

class OnboardingProgressBar extends StatelessWidget {
  const OnboardingProgressBar({
    super.key,
    required this.step,
    this.totalSteps = 5,
  });

  final int step;
  final int totalSteps;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Step $step of $totalSteps',
      child: ExcludeSemantics(
        child: Row(
          children: List.generate(
            totalSteps,
            (index) => Expanded(
              child: Container(
                height: AppResponsive.value(context, 3),
                margin: EdgeInsets.only(
                  right: index == totalSteps - 1
                      ? 0
                      : AppResponsive.value(context, 4.5),
                ),
                decoration: BoxDecoration(
                  color: index < step
                      ? AppColors.lime
                      : AppColors.softGreen.withValues(alpha: .3),
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Scrollable onboarding body that fills the screen, so a [Spacer] can push
/// the actions to the bottom; the last child stays above the home indicator.
class OnboardingContent extends StatelessWidget {
  const OnboardingContent({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.only(
            top:
                AppOverlayScaffold.contentTop(
                  context,
                  OnboardingHeader.height,
                ) +
                AppResponsive.value(context, 24),
          ),
          sliver: SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...children,
                SizedBox(
                  height: math.max(
                    MediaQuery.paddingOf(context).bottom,
                    AppResponsive.value(context, 10),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class OnboardingSectionLabel extends StatelessWidget {
  const OnboardingSectionLabel({
    super.key,
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 15),
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        SizedBox(height: AppResponsive.value(context, 3)),
        Text(subtitle, style: onboardingBodyStyle(context)),
      ],
    );
  }
}

class OnboardingChoiceWrap extends StatelessWidget {
  const OnboardingChoiceWrap({
    super.key,
    required this.values,
    required this.selected,
    required this.onTap,
  });

  final List<String> values;
  final Set<String> selected;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppResponsive.value(context, 8),
      runSpacing: AppResponsive.value(context, 8),
      children: values
          .map(
            (value) => OnboardingChoiceChip(
              label: value,
              selected: selected.contains(value),
              onTap: () => onTap(value),
            ),
          )
          .toList(),
    );
  }
}

/// Figma chip: 35 high pill; selected is green with a lime check and cream
/// bold text, unselected is surface green with a border-green outline.
class OnboardingChoiceChip extends StatelessWidget {
  const OnboardingChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.leadingIcon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Shown when not selected, such as "+" on an add action.
  final IconData? leadingIcon;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final icon = selected ? Icons.check_rounded : leadingIcon;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Ink(
            padding: EdgeInsets.fromLTRB(
              v(icon == null ? 12 : 13),
              v(8.5),
              v(12),
              v(8.5),
            ),
            decoration: ShapeDecoration(
              color: selected ? AppColors.green : AppColors.surfaceGreen,
              shape: StadiumBorder(
                side: selected
                    ? BorderSide.none
                    : const BorderSide(color: AppColors.borderGreen),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(
                    icon,
                    color: selected ? AppColors.lime : AppColors.green,
                    size: v(16),
                  ),
                  SizedBox(width: v(6)),
                ],
                Flexible(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: selected ? AppColors.cream : AppColors.darkGreen,
                      fontSize: AppResponsive.font(context, 12),
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class GoalOptionData {
  const GoalOptionData({
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    this.assetPath,
  });

  /// Stored goal value (also the label).
  final String title;
  final String description;
  final IconData icon;
  final Color color;

  /// Optional SVG icon used instead of [icon].
  final String? assetPath;
}

const onboardingGoalOptions = [
  GoalOptionData(
    title: 'Lose Weight',
    description: 'Build habits around your weight goal',
    icon: Icons.trending_down_rounded,
    color: AppColors.softGreen,
  ),
  GoalOptionData(
    title: 'Maintain Weight',
    description: 'Find a rhythm that works for you',
    icon: Icons.drag_handle_rounded,
    color: AppColors.yellow,
  ),
  GoalOptionData(
    title: 'Gain Weight',
    description: 'Make meals part of your routine',
    icon: Icons.trending_up_rounded,
    color: AppColors.peach,
  ),
  GoalOptionData(
    title: 'Build Muscle',
    description: 'Support your training with food',
    icon: Icons.fitness_center_rounded,
    color: AppColors.softGreen,
  ),
  GoalOptionData(
    title: 'Eat healthier',
    description: 'Bring more balance to everyday meals',
    icon: Icons.spa_rounded,
    color: AppColors.softGreen,
    assetPath: AppAssets.sprout,
  ),
];

/// Figma goal card: 76 high, surface green (green when selected), 44 icon
/// tile (lime when selected), title 15, subtitle 11 and a radio ring.
class OnboardingGoalOption extends StatelessWidget {
  const OnboardingGoalOption({
    super.key,
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final GoalOptionData option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final radius = BorderRadius.circular(v(28));
    final iconSize = v(22);
    final asset = option.assetPath;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Ink(
            padding: EdgeInsets.symmetric(horizontal: v(12), vertical: v(8)),
            decoration: BoxDecoration(
              color: selected ? AppColors.green : AppColors.surfaceGreen,
              borderRadius: radius,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: v(60)),
              child: Row(
                children: [
                  Container(
                    width: v(44),
                    height: v(44),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected ? AppColors.lime : option.color,
                      borderRadius: BorderRadius.circular(v(13)),
                    ),
                    child: asset != null
                        ? SvgPicture.asset(
                            asset,
                            width: iconSize,
                            height: iconSize,
                          )
                        : Icon(
                            option.icon,
                            color: AppColors.green,
                            size: iconSize,
                          ),
                  ),
                  SizedBox(width: v(12.5)),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          option.title,
                          style: TextStyle(
                            color: selected
                                ? AppColors.cream
                                : AppColors.darkGreen,
                            fontSize: AppResponsive.font(context, 15),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: v(2)),
                        Text(
                          option.description,
                          style: TextStyle(
                            color: selected
                                ? AppColors.softGreen
                                : AppColors.mutedGreen,
                            fontSize: AppResponsive.font(context, 11),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: v(8)),
                  Container(
                    width: v(20),
                    height: v(20),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected
                            ? AppColors.lime
                            : AppColors.borderGreen,
                        width: 1.5,
                      ),
                    ),
                    child: selected
                        ? Icon(
                            Icons.check_rounded,
                            size: v(12),
                            color: AppColors.lime,
                          )
                        : null,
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

/// Yellow allergen safety card (Figma Allergies).
class OnboardingSafetyNotice extends StatelessWidget {
  const OnboardingSafetyNotice({super.key});

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Container(
      padding: EdgeInsets.fromLTRB(v(16), v(16), v(16), v(18)),
      decoration: BoxDecoration(
        color: AppColors.yellow,
        borderRadius: BorderRadius.circular(v(26)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.verified_user_outlined,
                color: AppColors.green,
                size: v(19),
              ),
              SizedBox(width: v(8)),
              Expanded(
                child: Text(
                  'Always check before eating',
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 13.5),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: v(7)),
          Text(
            'We’ll keep these restrictions in your preferences. Always check '
            'labels and preparation details; suggestions can’t guarantee '
            'allergen-free food.',
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 12.5),
              height: 1.36,
            ),
          ),
        ],
      ),
    );
  }
}

/// Centred text action with a 44 pt tap target, e.g. "Skip food preferences".
class OnboardingTextLink extends StatelessWidget {
  const OnboardingTextLink({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: AppColors.darkGreen,
          minimumSize: const Size(0, 44),
          padding: EdgeInsets.symmetric(
            horizontal: AppResponsive.value(context, 10),
          ),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.darkGreen,
            fontSize: AppResponsive.font(context, 12.5),
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

TextStyle onboardingBodyStyle(BuildContext context) => TextStyle(
  color: AppColors.mutedGreen,
  fontSize: AppResponsive.font(context, 11.5),
  height: 1.45,
);
