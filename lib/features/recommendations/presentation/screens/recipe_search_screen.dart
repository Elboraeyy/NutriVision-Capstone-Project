import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_floating_navigation_bar.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../meal_plan/domain/entities/planned_meal.dart';
import '../../../meal_plan/presentation/bloc/meal_plan_bloc.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';
import '../../domain/entities/recipe.dart';
import '../bloc/recommendations_bloc.dart';
import '../widgets/discover_widgets.dart';
import '../widgets/recipe_search_widgets.dart';

/// Recipe Search & Filters (Figma "Recipe Search & Filters", 206:6745).
/// Filters apply as they change through [RecommendationsBloc]; "Show N
/// recipes" scrolls to the results. With [replaceMealId] it also lets the
/// user pick a recipe to replace a planned meal.
class RecipeSearchScreen extends StatefulWidget {
  const RecipeSearchScreen({
    super.key,
    this.replaceMealId,
    this.isDraftPlan = false,
  });

  /// Header height below the status bar at the 390 reference width (the 165
  /// Figma header).
  static const double headerHeight = 120;

  /// When non-null, allows selecting a recipe directly as a replacement
  /// for the planned meal with ID [replaceMealId].
  final String? replaceMealId;
  final bool isDraftPlan;

  @override
  State<RecipeSearchScreen> createState() => _RecipeSearchScreenState();
}

class _RecipeSearchScreenState extends State<RecipeSearchScreen> {
  static const _defaultPantry = [
    'Oats',
    'Berries',
    'Salmon',
    'Chicken',
    'Quinoa',
    'Chickpeas',
    'Spinach',
    'Avocado',
  ];

  /// Suggestions shown while no ingredient is selected.
  static const int _suggestionCount = 3;

  late final TextEditingController _searchController;
  final _resultsKey = GlobalKey();
  bool _filtersVisible = true;

  @override
  void initState() {
    super.initState();
    final bloc = context.read<RecommendationsBloc>();
    _searchController = TextEditingController(text: bloc.state.searchQuery);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  RecommendationsBloc get _bloc => context.read<RecommendationsBloc>();

  /// Profile favourites first, then the default pantry, without duplicates.
  List<String> _pantry(BuildContext context) {
    final merged = <String>[];
    final seen = <String>{};
    try {
      final profile = BlocProvider.of<OnboardingBloc>(
        context,
        listen: true,
      ).state.profile;
      for (final food in profile.favoriteFoods) {
        final trimmed = food.trim();
        if (trimmed.isNotEmpty && seen.add(trimmed.toLowerCase())) {
          merged.add(trimmed);
        }
      }
    } on FlutterError {
      // No onboarding state above this screen (e.g. in isolated tests).
    }
    for (final item in _defaultPantry) {
      if (seen.add(item.toLowerCase())) merged.add(item);
    }
    return merged;
  }

  void _addIngredient(RecommendationsState state, String ingredient) {
    final exists = state.selectedIngredients.any(
      (item) => item.toLowerCase() == ingredient.toLowerCase(),
    );
    if (!exists) _bloc.add(RecipeIngredientToggled(ingredient));
  }

  void _reset() {
    _searchController.clear();
    _bloc.add(const RecipeFiltersReset());
  }

  void _showResults() {
    FocusScope.of(context).unfocus();
    final target = _resultsKey.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      alignment: .3,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  void _openRecipe(Recipe recipe) {
    _bloc.add(RecipeDetailsRequested(recipe.id));
    GoRouter.maybeOf(
      context,
    )?.pushNamed('recipe-details', queryParameters: {'id': recipe.id});
  }

  // The bookmark icon shows the new state; no toast (as on Discover).
  void _toggleSaved(Recipe recipe) => _bloc.add(RecipeSaveToggled(recipe.id));

  void _goBack() {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else {
      Navigator.maybePop(context);
    }
  }

  void _selectRecipeForPlan(BuildContext context, Recipe recipe) {
    final replaceId = widget.replaceMealId;
    if (replaceId == null) return;

    MealPlanBloc? mealPlanBloc;
    try {
      mealPlanBloc = BlocProvider.of<MealPlanBloc>(context, listen: false);
    } on FlutterError {
      mealPlanBloc = null;
    }

    if (mealPlanBloc == null) {
      AppToast.show(
        context,
        message: 'Meal plan state is unavailable here.',
        type: AppToastType.warning,
      );
      return;
    }

    PlannedMeal? existing;
    if (widget.isDraftPlan) {
      // Draft meal ids are unique across every day of the draft.
      existing = mealPlanBloc.state.findDraftMeal(replaceId);
    } else {
      for (final meal
          in mealPlanBloc.state.activePlan?.meals ?? const <PlannedMeal>[]) {
        if (meal.id == replaceId) {
          existing = meal;
          break;
        }
      }
    }

    final slotType =
        existing?.type ??
        (recipe.mealTypes.isNotEmpty ? recipe.mealTypes.first : 'Lunch');
    final slotTime = existing?.time ?? _defaultTimeForType(slotType);
    final tileColorHex = existing?.tileColorHex ?? _tileColorForType(slotType);

    final replacement = PlannedMeal(
      id: replaceId,
      type: slotType,
      time: slotTime,
      title: recipe.title,
      calories: recipe.calories,
      protein: recipe.protein.replaceAll(' ', ''),
      carbs: recipe.carbs.replaceAll(' ', ''),
      fat: recipe.fat.replaceAll(' ', ''),
      imageUrl: recipe.imageUrl,
      allergens: recipe.allergens.isEmpty
          ? 'No declared allergens'
          : 'Contains: ${recipe.allergens.join(', ')}',
      tileColorHex: tileColorHex,
      recipeId: recipe.id,
      isLogged: existing?.isLogged ?? false,
    );

    mealPlanBloc.add(
      MealPlanMealReplaced(
        mealId: replaceId,
        newMeal: replacement,
        isForDraft: widget.isDraftPlan,
      ),
    );
    AppToast.show(
      context,
      message: 'Selected "${recipe.title}" for $slotType.',
      type: AppToastType.success,
    );
    _goBack();
  }

  static String _defaultTimeForType(String type) {
    switch (type.toLowerCase()) {
      case 'breakfast':
        return '8:00 AM';
      case 'lunch':
        return '12:30 PM';
      case 'dinner':
        return '7:00 PM';
      case 'snack':
        return '4:00 PM';
      default:
        return '1:00 PM';
    }
  }

  static int _tileColorForType(String type) {
    switch (type.toLowerCase()) {
      case 'breakfast':
        return 0xFFF1E6B9;
      case 'dinner':
        return 0xFFF2D7C8;
      case 'snack':
        return 0xFFF1E6B9;
      default:
        return 0xFFE1E8D6;
    }
  }

  @override
  Widget build(BuildContext context) {
    final replaceMode = widget.replaceMealId != null;
    final pantry = _pantry(context);

    return BlocBuilder<RecommendationsBloc, RecommendationsState>(
      builder: (context, state) => AppOverlayScaffold(
        header: DiscoverHeader(
          showBack: replaceMode,
          onBackTap: _goBack,
          title: replaceMode ? 'Choose a replacement.' : 'Find your next meal.',
          subtitle: replaceMode
              ? 'Pick a safe, balanced recipe for your plan.'
              : 'A few ingredients. Plenty of possibilities.',
          height: RecipeSearchScreen.headerHeight,
          savedCount: state.savedRecipes.length,
          onSavedTap: () =>
              GoRouter.maybeOf(context)?.pushNamed('saved-recipes'),
        ),
        body: _buildBody(context, state, pantry, replaceMode),
        foreground: Positioned(
          left: AppResponsive.value(context, 14),
          right: AppResponsive.value(context, 14),
          bottom: AppFloatingNavigationBar.bottomOffset(context),
          child: AppFloatingNavigationBar(
            selectedIndex: 2,
            onSelected: (index) {
              switch (index) {
                case 0:
                  context.go('/home');
                case 1:
                  context.go('/meal-plan');
                case 2:
                  context.go('/discover');
                case 3:
                  context.go('/progress');
                case 4:
                  context.go('/profile');
              }
            },
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    RecommendationsState state,
    List<String> pantry,
    bool replaceMode,
  ) {
    double v(double base) => AppResponsive.value(context, base);
    final matches = state.filteredRecipes;
    final loading =
        state.recipes.isEmpty &&
        (state.status == RecommendationsStatus.initial ||
            state.status == RecommendationsStatus.loading);
    final failed =
        state.recipes.isEmpty && state.status == RecommendationsStatus.failure;
    final suggestions = pantry
        .where(
          (item) => !state.selectedIngredients.any(
            (selected) => selected.toLowerCase() == item.toLowerCase(),
          ),
        )
        .take(_suggestionCount)
        .toList();

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        v(20),
        AppOverlayScaffold.contentTop(
              context,
              RecipeSearchScreen.headerHeight,
            ) +
            v(20),
        v(20),
        AppFloatingNavigationBar.bottomOffset(context) + v(96),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (replaceMode) ...[
            const RecipeReplaceNotice(),
            SizedBox(height: v(14)),
          ],
          DiscoverSearchBar(
            controller: _searchController,
            hintText: 'Search by recipe or ingredient',
            onChanged: (query) => _bloc.add(RecipeSearchChanged(query)),
            onFilterTap: () =>
                setState(() => _filtersVisible = !_filtersVisible),
          ),
          if (_filtersVisible) ...[
            SizedBox(height: v(18)),
            RecipeRefinePanel(
              selectedIngredients: state.selectedIngredients,
              suggestions: suggestions,
              onIngredientAdded: (item) => _addIngredient(state, item),
              onIngredientToggled: (item) =>
                  _bloc.add(RecipeIngredientToggled(item)),
              maxCalories: state.maxCalories,
              onCaloriesChanged: (value) =>
                  _bloc.add(RecipeCaloriesFilterChanged(value)),
              minProtein: state.minProtein,
              onProteinChanged: (value) =>
                  _bloc.add(RecipeProteinFilterChanged(value)),
              onReset: _reset,
              onShowResults: _showResults,
              matchesCount: matches.length,
            ),
          ],
          SizedBox(key: _resultsKey, height: v(26)),
          Semantics(
            header: true,
            child: Text(
              loading || failed
                  ? 'Recipes'
                  : '${matches.length} '
                        '${matches.length == 1 ? 'recipe matches' : 'recipes match'}',
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 21),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          SizedBox(height: v(16)),
          if (loading)
            Padding(
              padding: EdgeInsets.all(v(24)),
              child: const Center(
                child: CircularProgressIndicator(color: AppColors.green),
              ),
            )
          else if (failed)
            DiscoverStatusMessage(
              title: 'Couldn’t load recipes',
              message: 'Check your connection and try again.',
              actionLabel: 'Try again',
              onAction: () => _bloc.add(const RecommendationsStarted()),
            )
          else if (matches.isEmpty)
            DiscoverStatusMessage(
              title: 'No recipes match these filters',
              message:
                  'Try raising the calorie limit, lowering protein or '
                  'removing an ingredient.',
              actionLabel: 'Reset filters',
              onAction: _reset,
            )
          else
            for (var i = 0; i < matches.length; i++) ...[
              if (i > 0) SizedBox(height: v(16)),
              EverydayRecipeCard(
                recipe: matches[i],
                onTap: () => _openRecipe(matches[i]),
                onSaveTap: () => _toggleSaved(matches[i]),
              ),
              if (replaceMode) ...[
                SizedBox(height: v(8)),
                Align(
                  alignment: Alignment.centerRight,
                  child: RecipeUseForPlanButton(
                    recipeTitle: matches[i].title,
                    onPressed: () => _selectRecipeForPlan(context, matches[i]),
                  ),
                ),
              ],
            ],
        ],
      ),
    );
  }
}
