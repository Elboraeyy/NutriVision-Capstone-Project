import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/app_flow_header.dart';
import '../bloc/meal_plan_bloc.dart';
import '../../domain/entities/planned_meal.dart';
import '../widgets/planned_ai_recipe.dart';
import '../widgets/meal_plan_widgets.dart';
import '../../../profile/presentation/bloc/profile_bloc.dart';

/// Edit Meal Plan (Figma "Edit Meal Plan", 206:5118). Changes are saved as
/// they are made: "Generate new meal" and "Replace" update the plan directly.
class EditMealPlanScreen extends StatelessWidget {
  const EditMealPlanScreen({super.key});

  /// Header height below the status bar at the 390 reference width (the 174
  /// Figma flow header).
  static const double headerHeight = 134;

  void _goBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else {
      Navigator.maybePop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MealPlanBloc, MealPlanState>(
      listenWhen: (previous, current) =>
          previous.errorMessage != current.errorMessage ||
          previous.feedbackMessage != current.feedbackMessage,
      listener: (context, state) {
        final error = state.errorMessage;
        if (error != null) {
          AppToast.show(
            context,
            message: error.startsWith('Failed to cycle')
                ? 'Couldn’t generate a new meal. Try again.'
                : error,
            type: AppToastType.error,
          );
        } else if (state.feedbackMessage != null) {
          AppToast.show(
            context,
            message: state.feedbackMessage!,
            type: AppToastType.success,
          );
        }
      },
      builder: (context, state) {
        final plan = state.activePlan;
        return AppOverlayScaffold(
          header: AppFlowHeader(
            title: 'A good day ahead.',
            subtitle: plan == null
                ? 'Daily Meal Plan'
                : '${DateFormat('EEEE, MMM d, y').format(plan.date)} · '
                      'Daily Meal Plan',
            bodyHeight: headerHeight,
            onBack: () => _goBack(context),
          ),
          body: plan == null
              ? const Center(
                  child: CircularProgressIndicator(color: AppColors.green),
                )
              : _EditMealPlanBody(state: state),
        );
      },
    );
  }
}

class _EditMealPlanBody extends StatelessWidget {
  const _EditMealPlanBody({required this.state});

  final MealPlanState state;

  /// Opens the meal's recipe on top of Edit Plan, so going back returns here
  /// with the plan unchanged. Meals without a recipe are not tappable.
  /// The AI writes some alternatives when the user allows sharing their
  /// context with it (owner request, 2026-12-04).
  static bool _aiAllowed(BuildContext context) {
    try {
      return context.read<ProfileBloc>().state.settings.allowAiContext;
    } catch (_) {
      return false;
    }
  }

  VoidCallback? _recipeTap(BuildContext context, PlannedMeal meal) {
    // A recipe the AI wrote opens from the plan itself.
    final aiRecipe = plannedAiRecipe(meal);
    if (aiRecipe != null) {
      return () => GoRouter.maybeOf(context)?.pushNamed(
        'recipe-details',
        queryParameters: {'id': aiRecipe.id},
        extra: aiRecipe,
      );
    }
    final recipeId = meal.recipeId;
    if (recipeId == null || recipeId.isEmpty) return null;
    return () => GoRouter.maybeOf(
      context,
    )?.pushNamed('recipe-details', queryParameters: {'id': recipeId});
  }

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final plan = state.activePlan!;
    final cycling = state.isCyclingMeal;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        v(20),
        AppOverlayScaffold.contentTop(
              context,
              EditMealPlanScreen.headerHeight,
            ) +
            v(21),
        v(20),
        MediaQuery.paddingOf(context).bottom + v(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PlannedNutritionCard(nutrition: plan.nutrition),
          SizedBox(height: v(24)),
          Semantics(
            header: true,
            child: Text(
              'On your menu',
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 20),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          SizedBox(height: v(16)),
          if (plan.meals.isEmpty)
            const MealPlanEmptyDay()
          else
            for (var i = 0; i < plan.meals.length; i++) ...[
              if (i > 0) SizedBox(height: v(20)),
              PlannedMealCard(
                meal: plan.meals[i],
                color: plannedMealCardColor,
                showActions: true,
                tapLabel: 'Open recipe details',
                onTap: _recipeTap(context, plan.meals[i]),
                isCycling: cycling && state.cyclingMealId == plan.meals[i].id,
                actionsEnabled: !cycling,
                onCycleAlternative: () => context.read<MealPlanBloc>().add(
                  MealPlanAlternativeCycled(
                    mealId: plan.meals[i].id,
                    isForDraft: false,
                    includeAiRecipes: _aiAllowed(context),
                  ),
                ),
                onReplaceFromDiscover: () =>
                    GoRouter.maybeOf(context)?.pushNamed(
                      'recipe-search',
                      queryParameters: {
                        'replaceMealId': plan.meals[i].id,
                        'isDraft': 'false',
                      },
                    ),
              ),
            ],
          SizedBox(height: v(20)),
          Text(
            'Nutrition is estimated for the portions shown. Changes save as '
            'you make them. Replace opens Discover. Recheck allergens after '
            'every change.',
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 13),
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
