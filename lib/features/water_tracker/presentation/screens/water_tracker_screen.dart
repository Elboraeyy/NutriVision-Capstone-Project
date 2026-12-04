import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_floating_navigation_bar.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../bloc/water_bloc.dart';
import '../widgets/custom_water_input_section.dart';
import '../widgets/quick_add_water_section.dart';
import '../widgets/water_progress_card.dart';
import '../widgets/water_tracker_header.dart';

/// Thin route screen for logging daily water intake.
class WaterTrackerScreen extends StatelessWidget {
  const WaterTrackerScreen({super.key});

  void _goBack(BuildContext context) {
    if (Navigator.of(context).canPop()) {
      context.pop();
    } else {
      context.goNamed('home');
    }
  }

  void _onNavigationSelected(BuildContext context, int index) {
    switch (index) {
      case 0:
        _goBack(context);
      case 1:
        context.go('/meal-plan');
      case 2:
        context.go('/discover');
      case 3:
        context.go('/progress');
      case 4:
        context.go('/profile');
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateLabel = DateFormat('EEEE, MMM d').format(DateTime.now());

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppSystemUi.greenHeader,
        child: BlocConsumer<WaterBloc, WaterState>(
          listenWhen: (previous, current) =>
              previous.status != current.status ||
              previous.message != current.message,
          listener: (context, state) {
            if (state.status == WaterStatus.failure && state.message != null) {
              AppToast.show(
                context,
                message: state.message!,
                type: AppToastType.error,
              );
            }
          },
          builder: (context, state) {
            final sidePadding = AppResponsive.value(context, 20);
            final cardTop = AppOverlayScaffold.contentTop(
              context,
              WaterTrackerHeader.cardTop,
            );
            final cardHeight = AppResponsive.value(
              context,
              WaterProgressCard.height,
            );
            final navigationBottom = AppFloatingNavigationBar.bottomOffset(
              context,
            );
            // The floating navigation would cover the custom amount input
            // while typing, so it is hidden while the keyboard is open.
            final isKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

            return AppOverlayScaffold(
              header: WaterTrackerHeader(
                subtitle: 'Water tracker · $dateLabel',
                onBack: () => _goBack(context),
                onProfileTap: () => context.go('/profile'),
              ),
              body: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  sidePadding,
                  cardTop + cardHeight + AppResponsive.value(context, 16),
                  sidePadding,
                  navigationBottom + AppResponsive.value(context, 60 + 24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    QuickAddWaterSection(
                      selectedAmountMl: state.selectedQuickAddMl,
                      onAddWater: (amount) =>
                          context.read<WaterBloc>().add(WaterAdded(amount)),
                    ),
                    SizedBox(height: AppResponsive.value(context, 16)),
                    CustomWaterInputSection(
                      onAddWater: (amount) {
                        context.read<WaterBloc>().add(WaterAdded(amount));
                        AppToast.show(
                          context,
                          message: 'Added $amount ml water',
                          type: AppToastType.success,
                        );
                      },
                      onInvalidAmount: () => AppToast.show(
                        context,
                        message: 'Enter an amount above 0 ml.',
                        type: AppToastType.warning,
                      ),
                    ),
                  ],
                ),
              ),
              foregrounds: [
                Positioned(
                  top: cardTop,
                  left: sidePadding,
                  right: sidePadding,
                  height: cardHeight,
                  child: WaterProgressCard(water: state.water),
                ),
                if (!isKeyboardOpen)
                  Positioned(
                    left: AppResponsive.value(context, 10),
                    right: AppResponsive.value(context, 10),
                    bottom: navigationBottom,
                    child: AppFloatingNavigationBar(
                      selectedIndex: 0,
                      onSelected: (index) =>
                          _onNavigationSelected(context, index),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
