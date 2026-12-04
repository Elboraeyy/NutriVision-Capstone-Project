import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_progress_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/utils/amount_left.dart';
import '../../../../core/utils/display_name.dart';
import '../../../../core/widgets/app_floating_navigation_bar.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_scroll_forwarder.dart';
import '../../../../core/widgets/app_shrinking_pinned_card.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../auth/presentation/bloc/auth_session_bloc.dart';
import '../../../meals/domain/entities/logged_meal.dart';
import '../../../meals/domain/entities/meal_food_item.dart';
import '../../../meals/domain/entities/meal_nutrition.dart';
import '../../../meals/presentation/bloc/meals_bloc.dart';
import '../../../meals/presentation/widgets/meal_saved_sheet.dart';
import '../../../recommendations/presentation/bloc/recommendations_bloc.dart';
import '../../domain/entities/home_dashboard.dart';
import '../bloc/home_bloc.dart';
import '../../../water_tracker/presentation/bloc/water_bloc.dart';
import '../../../../core/widgets/app_motion.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../profile/presentation/bloc/profile_identity_bloc.dart';
import '../../../meals/domain/services/meal_slot_resolver.dart';

part '../widgets/home_widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<HomeBloc, HomeState>(
      listenWhen: (previous, current) =>
          current.status == HomeStatus.failure ||
          (previous.isSwappingSuggestion && !current.isSwappingSuggestion),
      listener: (context, state) {
        if (state.suggestionSwapFailed) {
          AppToast.show(
            context,
            message: 'Couldn’t find another suggestion. Try again.',
            type: AppToastType.error,
          );
          return;
        }
        if (state.status == HomeStatus.failure) {
          AppToast.show(
            context,
            message: 'We could not load your dashboard. Please try again.',
            type: AppToastType.error,
          );
        }
      },
      builder: (context, state) {
        if (state.dashboard == null) {
          return Scaffold(
            backgroundColor: AppColors.cream,
            body: Center(
              child: state.status == HomeStatus.failure
                  ? Text(state.message ?? 'Unable to load your dashboard.')
                  : const CircularProgressIndicator(color: AppColors.green),
            ),
          );
        }

        final dashboard = state.dashboard!;
        final userName = context.select(
          (AuthSessionBloc bloc) => bloc.state.user?.name,
        );
        // Respect the user's text size, capped so the floating dashboard
        // layout stays usable.
        return MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: AppSystemUi.greenHeader,
            child: _HomeLayout(
              dashboard: dashboard,
              userName: userName,
              selectedTab: state.selectedTab,
              onScanMeal: () => context.pushNamed('meal-scan'),
              onTabSelected: (index) {
                switch (index) {
                  case 0:
                    break;
                  case 1:
                    context.go('/meal-plan');
                    break;
                  case 2:
                    context.go('/discover');
                    break;
                  case 3:
                    context.go('/progress');
                    break;
                  case 4:
                    context.go('/profile');
                    break;
                }
              },
            ),
          ),
        );
      },
    );
  }
}
