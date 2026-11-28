import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_floating_navigation_bar.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../domain/entities/recipe.dart';
import '../bloc/recommendations_bloc.dart';
import '../widgets/recipe_details_widgets.dart';

/// Thin route screen for recipe details and culinary recommendations.
class RecipeDetailsScreen extends StatefulWidget {
  const RecipeDetailsScreen({super.key, this.recipeId});

  final String? recipeId;

  @override
  State<RecipeDetailsScreen> createState() => _RecipeDetailsScreenState();
}

class _RecipeDetailsScreenState extends State<RecipeDetailsScreen> {
  static const double _headerHeight = AppResponsive.standardHeaderHeight;

  @override
  void initState() {
    super.initState();
    _syncSelectedRecipe();
  }

  @override
  void didUpdateWidget(covariant RecipeDetailsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.recipeId != widget.recipeId) {
      _syncSelectedRecipe();
    }
  }

  void _syncSelectedRecipe() {
    final targetId = widget.recipeId;
    if (targetId == null || targetId.isEmpty) return;
    try {
      context.read<RecommendationsBloc>().add(RecipeDetailsRequested(targetId));
    } catch (_) {}
  }

  void _onNavSelected(BuildContext context, int index) {
    switch (index) {
      case 0:
        context.go('/home');
      case 1:
        context.go('/meal-plan');
      case 2:
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/discover');
        }
      case 3:
        context.go('/progress');
      case 4:
        context.go('/profile');
    }
  }

  Recipe _resolveRecipe(BuildContext context) {
    try {
      final state = BlocProvider.of<RecommendationsBloc>(
        context,
        listen: true,
      ).state;
      final id = widget.recipeId;
      if (id != null && id.isNotEmpty) {
        for (final recipe in state.recipes) {
          if (recipe.id == id) return recipe;
        }
        if (state.selectedRecipe?.id == id) {
          return state.selectedRecipe!;
        }
      }
      return state.selectedRecipe ??
          state.featuredRecipe ??
          fallbackDetailsRecipe;
    } catch (_) {
      return fallbackDetailsRecipe;
    }
  }

  bool _hasRecommendationsBloc(BuildContext context) {
    try {
      BlocProvider.of<RecommendationsBloc>(context, listen: false);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final recipe = _resolveRecipe(context);
    final hasBloc = _hasRecommendationsBloc(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: AppOverlayScaffold(
        header: RecipeDetailsHeader(
          headerHeight: _headerHeight,
          subtitle: recipe.tagline,
          isSaved: recipe.isSaved,
          onSaveTap: hasBloc
              ? () {
                  context.read<RecommendationsBloc>().add(
                    RecipeSaveToggled(recipe.id),
                  );
                  AppToast.show(
                    context,
                    message: recipe.isSaved
                        ? 'Removed from saved recipes'
                        : 'Saved to favorites',
                    type: AppToastType.success,
                  );
                }
              : null,
        ),
        body: _RecipeDetailsBody(headerHeight: _headerHeight, recipe: recipe),
        foreground: Positioned(
          left: AppResponsive.value(context, 14),
          right: AppResponsive.value(context, 14),
          bottom: AppFloatingNavigationBar.bottomOffset(context),
          child: AppFloatingNavigationBar(
            selectedIndex: 2,
            onSelected: (index) => _onNavSelected(context, index),
          ),
        ),
      ),
    );
  }
}

class _RecipeDetailsBody extends StatelessWidget {
  const _RecipeDetailsBody({required this.headerHeight, required this.recipe});

  final double headerHeight;
  final Recipe recipe;

  @override
  Widget build(BuildContext context) {
    final topPadding =
        AppOverlayScaffold.contentTop(context, headerHeight) +
        AppResponsive.value(context, 14);
    final bottomPadding = AppResponsive.value(context, 100);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppResponsive.value(context, 18),
        topPadding,
        AppResponsive.value(context, 18),
        bottomPadding,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RecipeHeroCard(recipe: recipe),
          SizedBox(height: AppResponsive.value(context, 14)),
          RecipeTitleSection(recipe: recipe),
          SizedBox(height: AppResponsive.value(context, 14)),
          RecipeNutritionBreakdownCard(recipe: recipe),
          SizedBox(height: AppResponsive.value(context, 16)),
          RecipeIngredientsSection(recipe: recipe),
          SizedBox(height: AppResponsive.value(context, 16)),
          RecipeCookingStepsSection(recipe: recipe),
          SizedBox(height: AppResponsive.value(context, 18)),
          RecipeActionSection(recipe: recipe),
        ],
      ),
    );
  }
}
