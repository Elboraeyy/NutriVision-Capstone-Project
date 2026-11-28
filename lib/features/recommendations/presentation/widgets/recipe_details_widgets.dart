import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../meal_plan/domain/entities/planned_meal.dart';
import '../../../meal_plan/presentation/bloc/meal_plan_bloc.dart';
import '../../../meals/domain/entities/logged_meal.dart';
import '../../../meals/domain/entities/meal_food_item.dart';
import '../../../meals/domain/entities/meal_nutrition.dart';
import '../../../meals/presentation/bloc/meals_bloc.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/entities/recipe_ingredient.dart';
import '../../domain/entities/recipe_step.dart';

/// Fallback recipe used only when [RecipeDetailsScreen] is rendered without
/// an active [RecommendationsBloc] in isolated widget tests.
const Recipe fallbackDetailsRecipe = Recipe(
  id: 'rec_lemon_salmon',
  title: 'Lemon salmon & couscous',
  description:
      'Bright lemon, flaky salmon and a fluffy couscous base. '
      'Simple ingredients, a satisfying bowl.',
  totalTime: '25 min total',
  difficulty: 'Easy',
  proteinPerServing: '30 g protein / serving',
  calories: 420,
  protein: '30g',
  carbs: '48g',
  fat: '12g',
  imageUrl:
      'https://images.unsplash.com/photo-1467003909585-2f8a72700288'
      '?auto=format&fit=crop&w=900&q=85',
  prepTime: '10',
  cookTime: '15 min',
  tagline: 'A fresh favorite, step by step.',
  allergens: {'Fish'},
  dietaryTags: {'pescatarian', 'high-protein'},
  mealTypes: {'Lunch', 'Dinner'},
  ingredients: [
    RecipeIngredient(name: 'Salmon fillets', amount: '240 g · 2 × 120 g'),
    RecipeIngredient(name: 'Dry couscous', amount: '100 g'),
    RecipeIngredient(name: 'Broccoli florets', amount: '160 g'),
    RecipeIngredient(name: 'Cherry tomatoes', amount: '100 g'),
    RecipeIngredient(name: 'Lemon', amount: '1 · zest & juice'),
    RecipeIngredient(name: 'Olive oil', amount: '2 tsp'),
    RecipeIngredient(name: 'Salt & black pepper', amount: '¼ tsp each'),
    RecipeIngredient(name: 'Boiling water', amount: '120 ml'),
  ],
  steps: [
    RecipeStep(
      number: '1',
      title: 'Prep the oven & vegetables',
      description:
          'Heat the oven to 200°C / 180°C fan. Pat the salmon dry. '
          'Cut the broccoli into small florets and halve the tomatoes. '
          'Zest and juice the lemon.',
    ),
    RecipeStep(
      number: '2',
      title: 'Season & roast',
      description:
          'Place salmon, broccoli and tomatoes on a lined tray. '
          'Toss with 2 tsp olive oil, half the lemon juice, all the zest, '
          '¼ tsp salt and ¼ tsp pepper. Roast for 12–15 min, until salmon '
          'reaches 63°C in the thickest part and vegetables are tender.',
    ),
    RecipeStep(
      number: '3',
      title: 'Fluff the couscous',
      description:
          'While the tray roasts, put 100 g couscous in a heatproof bowl. '
          'Pour over 120 ml boiling water. Cover for 5 min, or follow pack '
          'directions, then fluff with a fork. Stir in the remaining lemon juice.',
    ),
    RecipeStep(
      number: '4',
      title: 'Plate & enjoy',
      description:
          'Divide couscous and vegetables equally between 2 bowls. '
          'Add one 120 g salmon fillet to each. Serve warm. '
          'Refrigerate leftovers within 2 hours and eat within 2 days.',
    ),
  ],
);

class RecipeDetailsHeader extends StatelessWidget {
  const RecipeDetailsHeader({
    super.key,
    required this.headerHeight,
    this.subtitle = 'A fresh favorite, step by step.',
    this.isSaved = false,
    this.onSaveTap,
  });

  final double headerHeight;
  final String subtitle;
  final bool isSaved;
  final VoidCallback? onSaveTap;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Container(
      width: double.infinity,
      height: topInset + AppResponsive.value(context, headerHeight),
      padding: EdgeInsets.fromLTRB(
        AppResponsive.value(context, 20),
        topInset + AppResponsive.value(context, 10),
        AppResponsive.value(context, 20),
        AppResponsive.value(context, 18),
      ),
      decoration: BoxDecoration(
        color: AppColors.green,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(AppResponsive.value(context, 38)),
          bottomRight: Radius.circular(AppResponsive.value(context, 38)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => Navigator.maybePop(context),
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppResponsive.value(context, 4),
                      vertical: AppResponsive.value(context, 4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: Colors.white,
                          size: AppResponsive.value(context, 15),
                        ),
                        SizedBox(width: AppResponsive.value(context, 6)),
                        Text(
                          'Back',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: AppResponsive.font(context, 13),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (onSaveTap != null) ...[
                    Material(
                      color: AppColors.softGreen.withValues(alpha: 0.18),
                      shape: const CircleBorder(),
                      child: InkWell(
                        onTap: onSaveTap,
                        customBorder: const CircleBorder(),
                        child: Padding(
                          padding: EdgeInsets.all(
                            AppResponsive.value(context, 7),
                          ),
                          child: Icon(
                            isSaved
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            color: isSaved ? AppColors.lime : Colors.white,
                            size: AppResponsive.value(context, 17),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: AppResponsive.value(context, 8)),
                  ],
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppResponsive.value(context, 10),
                      vertical: AppResponsive.value(context, 4),
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.softGreen.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.explore_rounded,
                          color: AppColors.lime,
                          size: AppResponsive.value(context, 13),
                        ),
                        SizedBox(width: AppResponsive.value(context, 4)),
                        Text(
                          'DISCOVER',
                          style: TextStyle(
                            color: AppColors.lime,
                            fontSize: AppResponsive.font(context, 10),
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 10)),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              'Recipe details',
              style: TextStyle(
                color: Colors.white,
                fontSize: AppResponsive.font(context, 26),
                fontWeight: FontWeight.w800,
                height: 1.15,
              ),
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 4)),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.softGreen,
              fontSize: AppResponsive.font(context, 13),
            ),
          ),
        ],
      ),
    );
  }
}

class RecipeHeroCard extends StatelessWidget {
  const RecipeHeroCard({super.key, this.recipe});

  final Recipe? recipe;

  @override
  Widget build(BuildContext context) {
    final activeRecipe = recipe ?? fallbackDetailsRecipe;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 24)),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkGreen.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 24)),
        child: Stack(
          children: [
            Image.network(
              activeRecipe.imageUrl,
              height: AppResponsive.value(context, 200),
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) {
                return Container(
                  height: AppResponsive.value(context, 200),
                  width: double.infinity,
                  color: AppColors.softGreen,
                  child: Icon(
                    Icons.restaurant_rounded,
                    size: AppResponsive.value(context, 50),
                    color: AppColors.green,
                  ),
                );
              },
            ),
            Positioned(
              top: AppResponsive.value(context, 12),
              right: AppResponsive.value(context, 12),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: AppResponsive.value(context, 10),
                  vertical: AppResponsive.value(context, 5),
                ),
                decoration: BoxDecoration(
                  color: AppColors.darkGreen.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.local_fire_department_rounded,
                      color: AppColors.lime,
                      size: AppResponsive.value(context, 14),
                    ),
                    SizedBox(width: AppResponsive.value(context, 4)),
                    Text(
                      '${activeRecipe.calories} kcal',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: AppResponsive.font(context, 11),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RecipeTitleSection extends StatelessWidget {
  const RecipeTitleSection({super.key, this.recipe});

  final Recipe? recipe;

  @override
  Widget build(BuildContext context) {
    final activeRecipe = recipe ?? fallbackDetailsRecipe;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(AppResponsive.value(context, 16)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 22)),
        border: Border.all(color: AppColors.softGreen, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkGreen.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            activeRecipe.title,
            style: TextStyle(
              fontSize: AppResponsive.font(context, 21),
              fontWeight: FontWeight.w800,
              color: AppColors.darkGreen,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 10)),
          Wrap(
            spacing: AppResponsive.value(context, 8),
            runSpacing: AppResponsive.value(context, 8),
            children: [
              RecipeInfoChip(
                icon: Icons.schedule_rounded,
                text: activeRecipe.totalTime,
                backgroundColor: AppColors.softGreen,
              ),
              RecipeInfoChip(
                icon: Icons.auto_awesome_rounded,
                text: activeRecipe.difficulty,
                backgroundColor: AppColors.yellow,
              ),
              RecipeInfoChip(
                icon: Icons.fitness_center_rounded,
                text: activeRecipe.proteinPerServing,
                backgroundColor: AppColors.peach,
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 12)),
          Text(
            activeRecipe.description,
            style: TextStyle(
              fontSize: AppResponsive.font(context, 13),
              height: 1.5,
              color: AppColors.mutedGreen,
            ),
          ),
        ],
      ),
    );
  }
}

class RecipeInfoChip extends StatelessWidget {
  const RecipeInfoChip({
    super.key,
    required this.icon,
    required this.text,
    required this.backgroundColor,
  });

  final IconData icon;
  final String text;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: AppResponsive.value(context, 10),
        vertical: AppResponsive.value(context, 6),
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: AppResponsive.value(context, 13),
            color: AppColors.darkGreen,
          ),
          SizedBox(width: AppResponsive.value(context, 4)),
          Text(
            text,
            style: TextStyle(
              fontSize: AppResponsive.font(context, 11),
              color: AppColors.darkGreen,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class RecipeNutritionBreakdownCard extends StatelessWidget {
  const RecipeNutritionBreakdownCard({super.key, this.recipe});

  final Recipe? recipe;

  @override
  Widget build(BuildContext context) {
    final activeRecipe = recipe ?? fallbackDetailsRecipe;

    var targetNote =
        'Estimates vary with brands, portions and cooking. Not medical advice.';
    try {
      final targets = BlocProvider.of<OnboardingBloc>(
        context,
        listen: true,
      ).state.targets;
      if (targets.calories > 0) {
        final pct = ((activeRecipe.calories / targets.calories) * 100).round();
        targetNote =
            'Covers ~$pct% of your ${targets.calories} kcal daily target.';
      }
    } catch (_) {}

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(AppResponsive.value(context, 16)),
      decoration: BoxDecoration(
        color: AppColors.softGreen,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Estimated nutrition',
                      style: TextStyle(
                        fontSize: AppResponsive.font(context, 15),
                        fontWeight: FontWeight.w800,
                        color: AppColors.darkGreen,
                      ),
                    ),
                    SizedBox(height: AppResponsive.value(context, 4)),
                    Text(
                      'Per serving · Original recipe, no substitutions',
                      style: TextStyle(
                        fontSize: AppResponsive.font(context, 11),
                        color: AppColors.mutedGreen,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${activeRecipe.calories}',
                    style: TextStyle(
                      fontSize: AppResponsive.font(context, 28),
                      fontWeight: FontWeight.w800,
                      color: AppColors.darkGreen,
                      height: 1,
                    ),
                  ),
                  SizedBox(height: AppResponsive.value(context, 3)),
                  Text(
                    'kcal',
                    style: TextStyle(
                      fontSize: AppResponsive.font(context, 11),
                      fontWeight: FontWeight.w600,
                      color: AppColors.mutedGreen,
                    ),
                  ),
                ],
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 12)),
          Row(
            children: [
              Expanded(
                child: _MacroPill(
                  label: 'Protein',
                  value: '${activeRecipe.proteinGrams} g',
                  color: AppColors.cream,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MacroPill(
                  label: 'Carbs',
                  value: '${activeRecipe.carbsGrams} g',
                  color: AppColors.yellow,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MacroPill(
                  label: 'Fat',
                  value: '${activeRecipe.fatGrams} g',
                  color: AppColors.peach,
                ),
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 10)),
          Text(
            targetNote,
            style: TextStyle(
              fontSize: AppResponsive.font(context, 10.5),
              height: 1.4,
              color: AppColors.mutedGreen,
            ),
          ),
        ],
      ),
    );
  }
}

class _MacroPill extends StatelessWidget {
  const _MacroPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        vertical: AppResponsive.value(context, 10),
        horizontal: AppResponsive.value(context, 8),
      ),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: AppResponsive.font(context, 15),
                fontWeight: FontWeight.w800,
                color: AppColors.darkGreen,
              ),
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 3)),
          Text(
            label,
            style: TextStyle(
              fontSize: AppResponsive.font(context, 10),
              fontWeight: FontWeight.w600,
              color: AppColors.darkGreen,
            ),
          ),
        ],
      ),
    );
  }
}

class RecipeIngredientsSection extends StatelessWidget {
  const RecipeIngredientsSection({super.key, this.recipe});

  final Recipe? recipe;

  @override
  Widget build(BuildContext context) {
    final activeRecipe = recipe ?? fallbackDetailsRecipe;
    final ingredients = activeRecipe.ingredients;

    Set<String> userAllergies = const {};
    try {
      userAllergies = BlocProvider.of<OnboardingBloc>(
        context,
        listen: true,
      ).state.profile.activeAllergies;
    } catch (_) {}

    final matchedAllergens = activeRecipe.allergens
        .where(
          (a) => userAllergies.any((ua) => ua.toLowerCase() == a.toLowerCase()),
        )
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'What you’ll need',
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 18),
                  fontWeight: FontWeight.w800,
                  color: AppColors.darkGreen,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: AppResponsive.value(context, 9),
                vertical: AppResponsive.value(context, 4),
              ),
              decoration: BoxDecoration(
                color: AppColors.softGreen,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                '${ingredients.length} ${ingredients.length == 1 ? 'ingredient' : 'ingredients'}',
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 11),
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkGreen,
                ),
              ),
            ),
          ],
        ),
        if (matchedAllergens.isNotEmpty) ...[
          SizedBox(height: AppResponsive.value(context, 8)),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(AppResponsive.value(context, 10)),
            decoration: BoxDecoration(
              color: AppColors.peach,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.darkGreen,
                  size: AppResponsive.value(context, 16),
                ),
                SizedBox(width: AppResponsive.value(context, 8)),
                Expanded(
                  child: Text(
                    'Allergen notice: contains ${matchedAllergens.join(', ')}.',
                    style: TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: AppResponsive.font(context, 11.5),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        SizedBox(height: AppResponsive.value(context, 10)),
        Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: AppResponsive.value(context, 16),
            vertical: AppResponsive.value(context, 6),
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(
              AppResponsive.value(context, 22),
            ),
            border: Border.all(color: AppColors.softGreen, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: AppColors.darkGreen.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            children: List.generate(ingredients.length, (index) {
              final item = ingredients[index];
              final isLast = index == ingredients.length - 1;
              return _RecipeIngredientRow(
                name: item.name,
                amount: item.amount,
                isLast: isLast,
              );
            }),
          ),
        ),
      ],
    );
  }
}

class _RecipeIngredientRow extends StatelessWidget {
  const _RecipeIngredientRow({
    required this.name,
    required this.amount,
    required this.isLast,
  });

  final String name;
  final String amount;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: AppResponsive.value(context, 11)),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : const Border(
                bottom: BorderSide(color: AppColors.cream, width: 1.5),
              ),
      ),
      child: Row(
        children: [
          Container(
            width: AppResponsive.value(context, 8),
            height: AppResponsive.value(context, 8),
            decoration: const BoxDecoration(
              color: AppColors.lime,
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: AppResponsive.value(context, 10)),
          Expanded(
            child: Text(
              name,
              style: TextStyle(
                fontSize: AppResponsive.font(context, 13),
                fontWeight: FontWeight.w600,
                color: AppColors.darkGreen,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: AppResponsive.value(context, 8),
              vertical: AppResponsive.value(context, 3),
            ),
            decoration: BoxDecoration(
              color: AppColors.cream,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              amount,
              style: TextStyle(
                fontSize: AppResponsive.font(context, 11),
                fontWeight: FontWeight.w700,
                color: AppColors.darkGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class RecipeCookingStepsSection extends StatelessWidget {
  const RecipeCookingStepsSection({super.key, this.recipe});

  final Recipe? recipe;

  @override
  Widget build(BuildContext context) {
    final activeRecipe = recipe ?? fallbackDetailsRecipe;
    final steps = activeRecipe.steps;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                'Let’s get cooking',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 18),
                  fontWeight: FontWeight.w800,
                  color: AppColors.darkGreen,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: AppResponsive.value(context, 9),
                  vertical: AppResponsive.value(context, 4),
                ),
                decoration: BoxDecoration(
                  color: AppColors.yellow,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.timer_outlined,
                      size: AppResponsive.value(context, 13),
                      color: AppColors.darkGreen,
                    ),
                    SizedBox(width: AppResponsive.value(context, 4)),
                    Flexible(
                      child: Text(
                        'Prep ${activeRecipe.prepTime} · Cook ${activeRecipe.cookTime}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppResponsive.font(context, 11),
                          fontWeight: FontWeight.w700,
                          color: AppColors.darkGreen,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: AppResponsive.value(context, 12)),
        ...steps.map(
          (step) => Padding(
            padding: EdgeInsets.only(bottom: AppResponsive.value(context, 10)),
            child: _RecipeStepCard(
              number: step.number,
              title: step.title,
              description: step.description,
            ),
          ),
        ),
      ],
    );
  }
}

class _RecipeStepCard extends StatelessWidget {
  const _RecipeStepCard({
    required this.number,
    required this.title,
    required this.description,
  });

  final String number;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(AppResponsive.value(context, 14)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 18)),
        border: Border.all(color: AppColors.softGreen, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkGreen.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: AppResponsive.value(context, 28),
            height: AppResponsive.value(context, 28),
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.green,
              shape: BoxShape.circle,
            ),
            child: Text(
              number,
              style: TextStyle(
                fontSize: AppResponsive.font(context, 12),
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          SizedBox(width: AppResponsive.value(context, 12)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: AppResponsive.font(context, 14),
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGreen,
                  ),
                ),
                SizedBox(height: AppResponsive.value(context, 4)),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: AppResponsive.font(context, 12),
                    height: 1.45,
                    color: AppColors.mutedGreen,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class RecipeActionSection extends StatelessWidget {
  const RecipeActionSection({super.key, this.recipe});

  final Recipe? recipe;

  MealPlanBloc? _maybeMealPlanBloc(BuildContext context) {
    try {
      return BlocProvider.of<MealPlanBloc>(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  MealsBloc? _maybeMealsBloc(BuildContext context) {
    try {
      return BlocProvider.of<MealsBloc>(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  Future<void> _openAddToMealPlanSheet(
    BuildContext context,
    Recipe activeRecipe,
    MealPlanBloc mealPlanBloc,
  ) async {
    final now = DateTime.now();
    var selectedDateIndex = 0;
    var selectedSlot = activeRecipe.mealTypes.isNotEmpty
        ? activeRecipe.mealTypes.first
        : 'Lunch';

    final dayOptions = [
      (label: 'Today', date: now),
      (label: 'Tomorrow', date: now.add(const Duration(days: 1))),
      (
        label: DateFormat(
          'EEE, MMM d',
        ).format(now.add(const Duration(days: 2))),
        date: now.add(const Duration(days: 2)),
      ),
    ];
    const slots = ['Breakfast', 'Lunch', 'Dinner', 'Snack'];

    Set<String> userAllergies = const {};
    try {
      userAllergies = BlocProvider.of<OnboardingBloc>(
        context,
        listen: false,
      ).state.profile.activeAllergies;
    } catch (_) {}
    final matchedAllergens = activeRecipe.allergens
        .where(
          (a) => userAllergies.any((ua) => ua.toLowerCase() == a.toLowerCase()),
        )
        .toList();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  AppResponsive.value(sheetContext, 20),
                  AppResponsive.value(sheetContext, 12),
                  AppResponsive.value(sheetContext, 20),
                  AppResponsive.value(sheetContext, 24),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCE1D2),
                          borderRadius: BorderRadius.circular(100),
                        ),
                      ),
                    ),
                    SizedBox(height: AppResponsive.value(sheetContext, 14)),
                    Row(
                      children: [
                        Container(
                          width: AppResponsive.value(sheetContext, 38),
                          height: AppResponsive.value(sheetContext, 38),
                          decoration: const BoxDecoration(
                            color: AppColors.softGreen,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.calendar_month_rounded,
                            color: AppColors.green,
                            size: 20,
                          ),
                        ),
                        SizedBox(width: AppResponsive.value(sheetContext, 12)),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Add to Meal Plan',
                                style: TextStyle(
                                  color: AppColors.darkGreen,
                                  fontSize: AppResponsive.font(
                                    sheetContext,
                                    18,
                                  ),
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'Schedule into your upcoming daily menu',
                                style: TextStyle(
                                  color: AppColors.mutedGreen,
                                  fontSize: AppResponsive.font(
                                    sheetContext,
                                    12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: AppResponsive.value(sheetContext, 14)),
                    // Recipe preview card (Figma 185:6326)
                    Container(
                      padding: EdgeInsets.all(
                        AppResponsive.value(sheetContext, 10),
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7F8F0),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFDCE1D2)),
                      ),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.network(
                              activeRecipe.imageUrl,
                              width: AppResponsive.value(sheetContext, 72),
                              height: AppResponsive.value(sheetContext, 78),
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                width: AppResponsive.value(sheetContext, 72),
                                height: AppResponsive.value(sheetContext, 78),
                                color: AppColors.softGreen,
                                child: const Icon(
                                  Icons.restaurant_rounded,
                                  color: AppColors.green,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: AppResponsive.value(sheetContext, 12),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  activeRecipe.title,
                                  style: TextStyle(
                                    color: AppColors.darkGreen,
                                    fontSize: AppResponsive.font(
                                      sheetContext,
                                      14,
                                    ),
                                    fontWeight: FontWeight.w800,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                SizedBox(
                                  height: AppResponsive.value(sheetContext, 4),
                                ),
                                Text(
                                  '${activeRecipe.totalTime} · ${activeRecipe.difficulty}',
                                  style: TextStyle(
                                    color: AppColors.mutedGreen,
                                    fontSize: AppResponsive.font(
                                      sheetContext,
                                      11.5,
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  height: AppResponsive.value(sheetContext, 6),
                                ),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    _SheetMacroChip(
                                      label: '${activeRecipe.calories} kcal',
                                    ),
                                    _SheetMacroChip(
                                      label: 'P ${activeRecipe.protein}',
                                    ),
                                    _SheetMacroChip(
                                      label: 'C ${activeRecipe.carbs}',
                                    ),
                                    _SheetMacroChip(
                                      label: 'F ${activeRecipe.fat}',
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: AppResponsive.value(sheetContext, 16)),
                    Text(
                      'Day',
                      style: TextStyle(
                        color: AppColors.darkGreen,
                        fontSize: AppResponsive.font(sheetContext, 13),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: AppResponsive.value(sheetContext, 8)),
                    Wrap(
                      spacing: AppResponsive.value(sheetContext, 8),
                      children: List.generate(dayOptions.length, (i) {
                        final isSelected = selectedDateIndex == i;
                        return ChoiceChip(
                          label: Text(dayOptions[i].label),
                          selected: isSelected,
                          selectedColor: AppColors.green,
                          checkmarkColor: Colors.white,
                          backgroundColor: AppColors.cream,
                          labelStyle: TextStyle(
                            color: isSelected
                                ? Colors.white
                                : AppColors.darkGreen,
                            fontWeight: FontWeight.w700,
                            fontSize: AppResponsive.font(sheetContext, 12),
                          ),
                          onSelected: (_) {
                            setSheetState(() => selectedDateIndex = i);
                          },
                        );
                      }),
                    ),
                    SizedBox(height: AppResponsive.value(sheetContext, 14)),
                    Text(
                      'Meal occasion',
                      style: TextStyle(
                        color: AppColors.darkGreen,
                        fontSize: AppResponsive.font(sheetContext, 13),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: AppResponsive.value(sheetContext, 8)),
                    Wrap(
                      spacing: AppResponsive.value(sheetContext, 8),
                      children: slots.map((slot) {
                        final isSelected = selectedSlot == slot;
                        return ChoiceChip(
                          label: Text(slot),
                          selected: isSelected,
                          selectedColor: AppColors.green,
                          checkmarkColor: Colors.white,
                          backgroundColor: AppColors.cream,
                          labelStyle: TextStyle(
                            color: isSelected
                                ? Colors.white
                                : AppColors.darkGreen,
                            fontWeight: FontWeight.w700,
                            fontSize: AppResponsive.font(sheetContext, 12),
                          ),
                          onSelected: (_) {
                            setSheetState(() => selectedSlot = slot);
                          },
                        );
                      }).toList(),
                    ),
                    SizedBox(height: AppResponsive.value(sheetContext, 14)),
                    // Profile restrictions card (Figma 185:6326)
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(
                        AppResponsive.value(sheetContext, 12),
                      ),
                      decoration: BoxDecoration(
                        color: matchedAllergens.isEmpty
                            ? AppColors.softGreen.withValues(alpha: 0.6)
                            : const Color(0xFFFFF3E0),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            matchedAllergens.isEmpty
                                ? Icons.verified_user_rounded
                                : Icons.warning_amber_rounded,
                            size: 18,
                            color: matchedAllergens.isEmpty
                                ? AppColors.green
                                : const Color(0xFFD97706),
                          ),
                          SizedBox(width: AppResponsive.value(sheetContext, 8)),
                          Expanded(
                            child: Text(
                              matchedAllergens.isEmpty
                                  ? (activeRecipe.allergens.isEmpty
                                        ? 'No declared allergens. Compatible with your profile settings.'
                                        : 'Contains ${activeRecipe.allergens.join(', ')} — safe for your declared allergies.')
                                  : 'Allergy warning: contains ${matchedAllergens.join(', ')}, which is in your active profile restrictions.',
                              style: TextStyle(
                                color: AppColors.darkGreen,
                                fontSize: AppResponsive.font(
                                  sheetContext,
                                  11.5,
                                ),
                                height: 1.35,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: AppResponsive.value(sheetContext, 16)),
                    SizedBox(
                      width: double.infinity,
                      height: AppResponsive.value(sheetContext, 48),
                      child: ElevatedButton(
                        onPressed: () {
                          final chosenDay = dayOptions[selectedDateIndex];
                          final planned = PlannedMeal(
                            id: 'plan_${activeRecipe.id}_${chosenDay.date.millisecondsSinceEpoch}',
                            type: selectedSlot,
                            time: _slotTime(selectedSlot),
                            title: activeRecipe.title,
                            calories: activeRecipe.calories,
                            protein: activeRecipe.protein.replaceAll(' ', ''),
                            carbs: activeRecipe.carbs.replaceAll(' ', ''),
                            fat: activeRecipe.fat.replaceAll(' ', ''),
                            imageUrl: activeRecipe.imageUrl,
                            allergens: activeRecipe.allergens.isEmpty
                                ? 'No declared allergens'
                                : 'Contains: ${activeRecipe.allergens.join(', ')}',
                            tileColorHex: _tileHex(selectedSlot),
                            recipeId: activeRecipe.id,
                          );
                          mealPlanBloc.add(
                            MealPlanMealAdded(
                              date: chosenDay.date,
                              meal: planned,
                            ),
                          );
                          Navigator.of(sheetContext).pop();
                          AppToast.show(
                            context,
                            message:
                                'Added "${activeRecipe.title}" to $selectedSlot (${chosenDay.label}).',
                            type: AppToastType.success,
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.green,
                          foregroundColor: Colors.white,
                          shape: const StadiumBorder(),
                          elevation: 0,
                        ),
                        child: Text(
                          'Confirm meal plan slot',
                          style: TextStyle(
                            fontSize: AppResponsive.font(sheetContext, 14),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: AppResponsive.value(sheetContext, 8)),
                    SizedBox(
                      width: double.infinity,
                      height: AppResponsive.value(sheetContext, 44),
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.darkGreen,
                          side: const BorderSide(color: Color(0xFFDCE1D2)),
                          shape: const StadiumBorder(),
                        ),
                        child: Text(
                          'Cancel',
                          style: TextStyle(
                            fontSize: AppResponsive.font(sheetContext, 13.5),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: AppResponsive.value(sheetContext, 8)),
                    Text(
                      'Scheduling a meal updates your planner only; it does not log consumption until you mark it eaten.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.mutedGreen,
                        fontSize: AppResponsive.font(sheetContext, 10.5),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _logRecipeToDiary(
    BuildContext context,
    Recipe activeRecipe,
    MealsBloc mealsBloc,
  ) {
    final now = DateTime.now();
    final category = activeRecipe.mealTypes.isNotEmpty
        ? activeRecipe.mealTypes.first
        : 'Lunch';
    final meal = LoggedMeal(
      id: 'recipe_log_${activeRecipe.id}_${now.millisecondsSinceEpoch}',
      name: activeRecipe.title,
      category: category,
      timeLabel: 'Today · ${DateFormat('h:mm a').format(now)}',
      servingLabel: '1 serving',
      imageUrl: activeRecipe.imageUrl,
      nutrition: MealNutrition.fromTotals(
        calories: activeRecipe.calories,
        proteinGrams: activeRecipe.proteinGrams,
        carbsGrams: activeRecipe.carbsGrams,
        fatGrams: activeRecipe.fatGrams,
      ),
      foods: [
        MealFoodItem(
          name: activeRecipe.title,
          amount: '1',
          unit: 'serving',
          caloriesPer100g: activeRecipe.calories.toDouble(),
          proteinPer100g: activeRecipe.proteinGrams.toDouble(),
          carbsPer100g: activeRecipe.carbsGrams.toDouble(),
          fatPer100g: activeRecipe.fatGrams.toDouble(),
          gramsPerServing: 100,
          allergens: activeRecipe.allergens,
        ),
      ],
      loggedAt: now,
      recipeId: activeRecipe.id,
    );

    mealsBloc.add(MealSaveRequested(meal));
    AppToast.show(
      context,
      message: 'Logged "${activeRecipe.title}" to today\'s diary.',
      type: AppToastType.success,
    );
  }

  static String _slotTime(String slot) {
    switch (slot) {
      case 'Breakfast':
        return '8:00 AM';
      case 'Lunch':
        return '12:30 PM';
      case 'Dinner':
        return '7:00 PM';
      default:
        return '4:00 PM';
    }
  }

  static int _tileHex(String slot) {
    switch (slot) {
      case 'Breakfast':
      case 'Snack':
        return 0xFFF1E6B9;
      case 'Dinner':
        return 0xFFF2D7C8;
      default:
        return 0xFFE1E8D6;
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeRecipe = recipe ?? fallbackDetailsRecipe;
    final mealPlanBloc = _maybeMealPlanBloc(context);
    final mealsBloc = _maybeMealsBloc(context);

    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: AppResponsive.value(context, 48),
          child: ElevatedButton.icon(
            onPressed: () {
              if (mealPlanBloc != null) {
                _openAddToMealPlanSheet(context, activeRecipe, mealPlanBloc);
              } else {
                AppToast.show(
                  context,
                  message: 'Open Meal Plan from home to schedule recipes.',
                  type: AppToastType.info,
                );
              }
            },
            icon: Icon(
              Icons.calendar_month_rounded,
              size: AppResponsive.value(context, 18),
            ),
            label: Text(
              'Add to Meal Plan',
              style: TextStyle(
                fontSize: AppResponsive.font(context, 14),
                fontWeight: FontWeight.w700,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.green,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: const StadiumBorder(),
            ),
          ),
        ),
        if (mealsBloc != null) ...[
          SizedBox(height: AppResponsive.value(context, 10)),
          SizedBox(
            width: double.infinity,
            height: AppResponsive.value(context, 44),
            child: OutlinedButton.icon(
              onPressed: () =>
                  _logRecipeToDiary(context, activeRecipe, mealsBloc),
              icon: Icon(
                Icons.check_circle_outline_rounded,
                size: AppResponsive.value(context, 18),
              ),
              label: Text(
                'Log to today’s diary',
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 13.5),
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.green,
                side: const BorderSide(color: AppColors.green, width: 1.4),
                shape: const StadiumBorder(),
              ),
            ),
          ),
        ],
        SizedBox(height: AppResponsive.value(context, 10)),
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppResponsive.value(context, 10),
          ),
          child: Text(
            'Review serving, date and meal before confirming. '
            'Saving or planning doesn’t log consumption.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: AppResponsive.font(context, 11),
              height: 1.4,
              color: AppColors.mutedGreen,
            ),
          ),
        ),
      ],
    );
  }
}

class _SheetMacroChip extends StatelessWidget {
  const _SheetMacroChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: const Color(0xFFDCE1D2)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.darkGreen,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
