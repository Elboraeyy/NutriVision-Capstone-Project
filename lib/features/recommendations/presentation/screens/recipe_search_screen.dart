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

/// Recipe search and interactive filtering screen matching Figma node 206:6745.
class RecipeSearchScreen extends StatefulWidget {
  const RecipeSearchScreen({
    super.key,
    this.replaceMealId,
    this.isDraftPlan = false,
  });

  /// When non-null, allows selecting a recipe directly as a replacement
  /// for the planned meal with ID [replaceMealId].
  final String? replaceMealId;
  final bool isDraftPlan;

  @override
  State<RecipeSearchScreen> createState() => _RecipeSearchScreenState();
}

class _RecipeSearchScreenState extends State<RecipeSearchScreen> {
  late final TextEditingController _searchController;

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

  List<String> _buildPantryItems(BuildContext context) {
    final merged = <String>[];
    final seen = <String>{};
    try {
      final profile = BlocProvider.of<OnboardingBloc>(
        context,
        listen: true,
      ).state.profile;
      for (final food in profile.favoriteFoods) {
        final key = food.trim().toLowerCase();
        if (key.isNotEmpty && seen.add(key)) {
          merged.add(food.trim());
        }
      }
    } catch (_) {}
    for (final base in _defaultPantry) {
      if (seen.add(base.toLowerCase())) {
        merged.add(base);
      }
    }
    return merged;
  }

  void _selectRecipeForPlan(BuildContext context, Recipe recipe) {
    final replaceId = widget.replaceMealId;
    if (replaceId == null) return;

    MealPlanBloc? mealPlanBloc;
    try {
      mealPlanBloc = BlocProvider.of<MealPlanBloc>(context, listen: false);
    } catch (_) {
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

    final targetPlan = widget.isDraftPlan
        ? mealPlanBloc.state.draftPlan
        : mealPlanBloc.state.activePlan;
    PlannedMeal? existing;
    if (targetPlan != null) {
      for (final meal in targetPlan.meals) {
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
    if (context.canPop()) {
      context.pop();
    }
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
    final isPlanReplaceMode = widget.replaceMealId != null;
    final pantryItems = _buildPantryItems(context);

    return BlocBuilder<RecommendationsBloc, RecommendationsState>(
      builder: (context, state) {
        final matches = state.filteredRecipes;
        final headerHeight = AppOverlayScaffold.contentTop(
          context,
          AppResponsive.standardHeaderHeight,
        );

        return AppOverlayScaffold(
          header: DiscoverHeader(
            showBack: true,
            title: isPlanReplaceMode
                ? 'Choose a replacement.'
                : 'Find your next meal.',
            subtitle: isPlanReplaceMode
                ? 'Pick a safe, balanced recipe for your meal plan.'
                : 'A few ingredients. Plenty of possibilities.',
            savedCount: state.savedRecipes.length,
            onSavedTap: () => context.pushNamed('saved-recipes'),
          ),
          body: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppResponsive.value(context, 20),
              headerHeight + AppResponsive.value(context, 14),
              AppResponsive.value(context, 20),
              AppResponsive.value(context, 32),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isPlanReplaceMode) ...[
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(
                      horizontal: AppResponsive.value(context, 14),
                      vertical: AppResponsive.value(context, 10),
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.softGreen,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.green.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.swap_horiz_rounded,
                          color: AppColors.green,
                          size: AppResponsive.value(context, 18),
                        ),
                        SizedBox(width: AppResponsive.value(context, 8)),
                        Expanded(
                          child: Text(
                            'Tap "Use for plan" on any matching recipe to swap it into your schedule.',
                            style: TextStyle(
                              color: AppColors.darkGreen,
                              fontSize: AppResponsive.font(context, 11.5),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: AppResponsive.value(context, 12)),
                ],
                DiscoverSearchBar(
                  controller: _searchController,
                  hintText: 'Search by recipe or ingredient',
                  onChanged: (val) {
                    context.read<RecommendationsBloc>().add(
                      RecipeSearchChanged(val),
                    );
                  },
                ),
                SizedBox(height: AppResponsive.value(context, 16)),
                RefineRecipesPanel(
                  pantryItems: pantryItems,
                  selectedIngredients: state.selectedIngredients,
                  onIngredientToggled: (ing) {
                    context.read<RecommendationsBloc>().add(
                      RecipeIngredientToggled(ing),
                    );
                  },
                  maxCalories: state.maxCalories,
                  onCaloriesChanged: (cal) {
                    context.read<RecommendationsBloc>().add(
                      RecipeCaloriesFilterChanged(cal),
                    );
                  },
                  minProtein: state.minProtein,
                  onProteinChanged: (prot) {
                    context.read<RecommendationsBloc>().add(
                      RecipeProteinFilterChanged(prot),
                    );
                  },
                  onReset: () {
                    _searchController.clear();
                    context.read<RecommendationsBloc>().add(
                      const RecipeFiltersReset(),
                    );
                    AppToast.show(
                      context,
                      message: 'Filters reset',
                      type: AppToastType.info,
                    );
                  },
                  onApply: () {
                    AppToast.show(
                      context,
                      message: 'Showing ${matches.length} matching recipes',
                      type: AppToastType.success,
                    );
                  },
                  matchesCount: matches.length,
                ),
                SizedBox(height: AppResponsive.value(context, 24)),
                Text(
                  '${matches.length} ${matches.length == 1 ? 'recipe matches' : 'recipes match'}',
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 17),
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                SizedBox(height: AppResponsive.value(context, 12)),
                if (matches.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(AppResponsive.value(context, 24)),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFDCE1D2)),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.search_off_rounded,
                          size: AppResponsive.value(context, 42),
                          color: AppColors.mutedGreen,
                        ),
                        SizedBox(height: AppResponsive.value(context, 10)),
                        Text(
                          'No recipes found matching these filters',
                          style: TextStyle(
                            color: AppColors.darkGreen,
                            fontSize: AppResponsive.font(context, 14),
                            fontWeight: FontWeight.w700,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        SizedBox(height: AppResponsive.value(context, 4)),
                        Text(
                          'Try relaxing calorie or protein limits or clearing selected ingredients.',
                          style: TextStyle(
                            color: AppColors.mutedGreen,
                            fontSize: AppResponsive.font(context, 12),
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                else
                  ...matches.map(
                    (recipe) => Padding(
                      padding: EdgeInsets.only(
                        bottom: AppResponsive.value(context, 12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          EverydayRecipeCard(
                            recipe: recipe,
                            onTap: () {
                              context.read<RecommendationsBloc>().add(
                                RecipeDetailsRequested(recipe.id),
                              );
                              context.pushNamed(
                                'recipe-details',
                                queryParameters: {'id': recipe.id},
                              );
                            },
                            onSaveTap: () {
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
                            },
                          ),
                          if (isPlanReplaceMode) ...[
                            SizedBox(height: AppResponsive.value(context, 6)),
                            Align(
                              alignment: Alignment.centerRight,
                              child: OutlinedButton.icon(
                                onPressed: () =>
                                    _selectRecipeForPlan(context, recipe),
                                icon: Icon(
                                  Icons.check_circle_outline_rounded,
                                  size: AppResponsive.value(context, 16),
                                ),
                                label: const Text('Use for plan'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.green,
                                  side: const BorderSide(
                                    color: AppColors.green,
                                  ),
                                  shape: const StadiumBorder(),
                                  padding: EdgeInsets.symmetric(
                                    horizontal: AppResponsive.value(
                                      context,
                                      14,
                                    ),
                                    vertical: AppResponsive.value(context, 6),
                                  ),
                                  textStyle: TextStyle(
                                    fontSize: AppResponsive.font(context, 12),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                SizedBox(height: AppResponsive.value(context, 100)),
              ],
            ),
          ),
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
