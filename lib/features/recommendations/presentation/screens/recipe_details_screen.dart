import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_floating_navigation_bar.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../domain/entities/recipe.dart';
import '../bloc/recommendations_bloc.dart';
import '../widgets/discover_widgets.dart';
import '../widgets/recipe_details_widgets.dart';

/// Recipe Details (Figma "Recipe Details", 206:6617, route `recipe-details`).
class RecipeDetailsScreen extends StatefulWidget {
  const RecipeDetailsScreen({super.key, this.recipeId, this.previewRecipe});

  /// Header height below the status bar at the 390 reference width (the 171
  /// Figma header).
  static const double headerHeight = 125;

  final String? recipeId;

  /// A recipe that is not in the catalog (for example one the AI wrote). It is
  /// shown as given, without saving or planning.
  final Recipe? previewRecipe;

  @override
  State<RecipeDetailsScreen> createState() => _RecipeDetailsScreenState();
}

class _RecipeDetailsScreenState extends State<RecipeDetailsScreen> {
  @override
  void initState() {
    super.initState();
    _syncSelectedRecipe();
  }

  @override
  void didUpdateWidget(covariant RecipeDetailsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.recipeId != widget.recipeId) _syncSelectedRecipe();
  }

  RecommendationsBloc? _maybeBloc(BuildContext context, {bool listen = false}) {
    try {
      return BlocProvider.of<RecommendationsBloc>(context, listen: listen);
    } on FlutterError {
      return null;
    }
  }

  void _syncSelectedRecipe() {
    final targetId = widget.recipeId;
    if (widget.previewRecipe != null || targetId == null || targetId.isEmpty) {
      return;
    }
    _maybeBloc(context)?.add(RecipeDetailsRequested(targetId));
  }

  void _goBack() {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else if (router != null) {
      router.go('/discover');
    } else {
      Navigator.maybePop(context);
    }
  }

  void _onNavSelected(int index) {
    final router = GoRouter.maybeOf(context);
    switch (index) {
      case 0:
        router?.go('/home');
      case 1:
        router?.go('/meal-plan');
      case 2:
        router?.go('/discover');
      case 3:
        router?.go('/progress');
      case 4:
        router?.go('/profile');
    }
  }

  /// The requested recipe, or the selected/featured one when no id is given.
  /// Without a [RecommendationsBloc] (isolated tests) the fallback is used.
  static Recipe? _resolve(RecommendationsState state, String? id) {
    if (id != null && id.isNotEmpty) {
      for (final recipe in state.recipes) {
        if (recipe.id == id) return recipe;
      }
      final selected = state.selectedRecipe;
      return selected?.id == id ? selected : null;
    }
    return state.selectedRecipe ?? state.featuredRecipe;
  }

  @override
  Widget build(BuildContext context) {
    final bloc = _maybeBloc(context, listen: true);
    final state = bloc?.state;
    final preview = widget.previewRecipe;
    final recipe =
        preview ??
        (state == null
            ? fallbackDetailsRecipe
            : _resolve(state, widget.recipeId));
    final loading =
        preview == null &&
        recipe == null &&
        (state!.status == RecommendationsStatus.initial ||
            state.status == RecommendationsStatus.loading);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: AppOverlayScaffold(
        header: DiscoverHeader(
          showBack: true,
          onBackTap: _goBack,
          title: 'Recipe details',
          subtitle: 'A fresh favorite, step by step.',
          height: RecipeDetailsScreen.headerHeight,
        ),
        body: recipe == null
            ? _buildStatus(context, loading)
            : _RecipeDetailsBody(
                recipe: recipe,
                // The bookmark icon shows the new state; no toast.
                onSaveTap: bloc == null || preview != null
                    ? null
                    : () => bloc.add(RecipeSaveToggled(recipe.id)),
                showActions: preview == null,
              ),
        foreground: Positioned(
          left: AppResponsive.value(context, 14),
          right: AppResponsive.value(context, 14),
          bottom: AppFloatingNavigationBar.bottomOffset(context),
          child: AppFloatingNavigationBar(
            selectedIndex: 2,
            onSelected: _onNavSelected,
          ),
        ),
      ),
    );
  }

  Widget _buildStatus(BuildContext context, bool loading) {
    double v(double base) => AppResponsive.value(context, base);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        v(20),
        AppOverlayScaffold.contentTop(
              context,
              RecipeDetailsScreen.headerHeight,
            ) +
            v(24),
        v(20),
        AppFloatingNavigationBar.bottomOffset(context) + v(96),
      ),
      child: loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.green),
            )
          : DiscoverStatusMessage(
              title: 'Couldn’t find this recipe',
              message: 'It may have been removed. Try another one in Discover.',
              actionLabel: 'Back to Discover',
              onAction: _goBack,
            ),
    );
  }
}

class _RecipeDetailsBody extends StatelessWidget {
  const _RecipeDetailsBody({
    required this.recipe,
    this.onSaveTap,
    this.showActions = true,
  });

  final Recipe recipe;
  final VoidCallback? onSaveTap;
  final bool showActions;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        v(20),
        AppOverlayScaffold.contentTop(
              context,
              RecipeDetailsScreen.headerHeight,
            ) +
            v(22),
        v(20),
        AppFloatingNavigationBar.bottomOffset(context) + v(96),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RecipeHeroCard(recipe: recipe, onSaveTap: onSaveTap),
          SizedBox(height: v(22)),
          RecipeTitleSection(recipe: recipe),
          SizedBox(height: v(26)),
          RecipeIngredientsSection(recipe: recipe),
          SizedBox(height: v(26)),
          RecipeCookingStepsSection(recipe: recipe),
          SizedBox(height: v(26)),
          RecipeNutritionBreakdownCard(recipe: recipe),
          if (showActions) ...[
            SizedBox(height: v(24)),
            RecipeActionSection(recipe: recipe),
          ],
        ],
      ),
    );
  }
}
