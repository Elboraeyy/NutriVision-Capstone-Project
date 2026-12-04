import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../meal_plan/presentation/bloc/meal_plan_bloc.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/entities/recipe_ingredient.dart';
import '../../domain/entities/recipe_step.dart';
import 'discover_widgets.dart';
import 'recipe_add_to_plan_sheet.dart';
import '../../../../core/utils/display_name.dart';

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
    RecipeIngredient(name: 'Olive oil', amount: '2 small spoon'),
    RecipeIngredient(name: 'Salt & black pepper', amount: '¼ small spoon each'),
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
          'Toss with 2 small spoon olive oil, half the lemon juice, all the zest, '
          '¼ small spoon salt and ¼ small spoon pepper. Roast for 12–15 min, until salmon '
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

// Recipe Details sections, matching the Figma "Recipe Details" frame
// (206:6617) at the 390 reference width. See
// docs/figma/recommendations/recipe-details/design-notes.md. The header comes
// from discover_widgets.dart.

TextStyle _sectionTitleStyle(BuildContext context) => TextStyle(
  color: AppColors.darkGreen,
  fontSize: AppResponsive.font(context, 20),
  fontWeight: FontWeight.w800,
);

/// Recipe photo (icon fallback) with the bookmark toggle in the corner.
class RecipeHeroCard extends StatelessWidget {
  const RecipeHeroCard({super.key, this.recipe, this.onSaveTap});

  final Recipe? recipe;

  /// Toggles the saved state; null hides the bookmark.
  final VoidCallback? onSaveTap;

  @override
  Widget build(BuildContext context) {
    final activeRecipe = recipe ?? fallbackDetailsRecipe;
    final height = AppResponsive.value(context, 230);
    Widget fallback() => Container(
      height: height,
      width: double.infinity,
      color: AppColors.softGreen,
      child: Icon(
        Icons.restaurant_rounded,
        size: AppResponsive.value(context, 48),
        color: AppColors.green.withValues(alpha: .6),
      ),
    );
    return Stack(
      children: [
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(
              AppResponsive.value(context, 20),
            ),
            child: SizedBox(
              height: height,
              width: double.infinity,
              child: AppNetworkImage(
                url: activeRecipe.imageUrl,
                placeholder: const ColoredBox(color: AppColors.softGreen),
                fallback: fallback(),
              ),
            ),
          ),
        ),
        if (onSaveTap != null)
          Positioned(
            top: AppResponsive.value(context, 6),
            right: AppResponsive.value(context, 6),
            child: RecipeBookmarkButton(
              recipe: activeRecipe,
              onPressed: onSaveTap!,
            ),
          ),
      ],
    );
  }
}

/// Title, time / difficulty / protein chips and description.
class RecipeTitleSection extends StatelessWidget {
  const RecipeTitleSection({super.key, this.recipe});

  final Recipe? recipe;

  @override
  Widget build(BuildContext context) {
    final activeRecipe = recipe ?? fallbackDetailsRecipe;
    double v(double base) => AppResponsive.value(context, base);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            activeRecipe.title,
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 25),
              fontWeight: FontWeight.w800,
              height: 1.2,
            ),
          ),
        ),
        SizedBox(height: v(12)),
        Wrap(
          spacing: v(8),
          runSpacing: v(8),
          children: [
            if (activeRecipe.totalTime.isNotEmpty)
              _RecipeChip(text: activeRecipe.totalTime, outlined: true),
            if (activeRecipe.difficulty.isNotEmpty)
              _RecipeChip(
                text: activeRecipe.difficulty,
                color: AppColors.yellow,
              ),
            if (activeRecipe.proteinPerServing.isNotEmpty)
              _RecipeChip(
                text: activeRecipe.proteinPerServing,
                color: AppColors.softGreen,
              ),
          ],
        ),
        SizedBox(height: v(14)),
        Text(
          activeRecipe.description,
          style: TextStyle(
            color: AppColors.mutedGreen,
            fontSize: AppResponsive.font(context, 14),
            height: 1.45,
          ),
        ),
      ],
    );
  }
}

class _RecipeChip extends StatelessWidget {
  const _RecipeChip({required this.text, this.color, this.outlined = false});

  final String text;
  final Color? color;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: AppResponsive.value(context, 32)),
      padding: EdgeInsets.symmetric(
        horizontal: AppResponsive.value(context, 12),
        vertical: AppResponsive.value(context, 6),
      ),
      decoration: BoxDecoration(
        color: outlined ? Colors.transparent : color,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 20)),
        border: outlined ? Border.all(color: AppColors.borderGreen) : null,
      ),
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.darkGreen,
          fontSize: AppResponsive.font(context, 13),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// "Estimated nutrition" card: per-serving calories and macro tiles.
class RecipeNutritionBreakdownCard extends StatelessWidget {
  const RecipeNutritionBreakdownCard({super.key, this.recipe});

  final Recipe? recipe;

  @override
  Widget build(BuildContext context) {
    final activeRecipe = recipe ?? fallbackDetailsRecipe;
    double v(double base) => AppResponsive.value(context, base);
    final tiles = [
      ('${activeRecipe.calories}', 'kcal', AppColors.softGreen),
      ('${activeRecipe.proteinGrams} g', 'Protein', AppColors.softGreen),
      ('${activeRecipe.carbsGrams} g', 'Carbs', AppColors.yellow),
      ('${activeRecipe.fatGrams} g', 'Fat', AppColors.peach),
    ];
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(v(18), v(20), v(18), v(20)),
      decoration: BoxDecoration(
        color: AppColors.surfaceGreen,
        borderRadius: BorderRadius.circular(v(28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              'Estimated nutrition',
              style: _sectionTitleStyle(context),
            ),
          ),
          SizedBox(height: v(10)),
          Text(
            'Per serving · Original recipe, no substitutions',
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 13),
            ),
          ),
          SizedBox(height: v(14)),
          Row(
            children: [
              for (var i = 0; i < tiles.length; i++) ...[
                if (i > 0) SizedBox(width: v(8)),
                Expanded(
                  child: _NutritionTile(
                    value: tiles[i].$1,
                    label: tiles[i].$2,
                    color: tiles[i].$3,
                  ),
                ),
              ],
            ],
          ),
          SizedBox(height: v(14)),
          Text(
            'Estimates vary with brands, portions and cooking. Not medical '
            'advice.',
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

class _NutritionTile extends StatelessWidget {
  const _NutritionTile({
    required this.value,
    required this.label,
    required this.color,
  });

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$value $label',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          AppResponsive.value(context, 10),
          AppResponsive.value(context, 10),
          AppResponsive.value(context, 6),
          AppResponsive.value(context, 10),
        ),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(AppResponsive.value(context, 18)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                maxLines: 1,
                style: TextStyle(
                  color: AppColors.darkGreen,
                  fontSize: AppResponsive.font(context, 20),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            SizedBox(height: AppResponsive.value(context, 4)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  color: AppColors.darkGreen,
                  fontSize: AppResponsive.font(context, 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "What you'll need": ingredient rows with dividers, plus a notice when
/// the recipe contains one of the user's saved allergens.
class RecipeIngredientsSection extends StatelessWidget {
  const RecipeIngredientsSection({super.key, this.recipe});

  final Recipe? recipe;

  @override
  Widget build(BuildContext context) {
    final activeRecipe = recipe ?? fallbackDetailsRecipe;
    final ingredients = activeRecipe.ingredients;
    double v(double base) => AppResponsive.value(context, base);

    Set<String> userAllergies = const {};
    try {
      userAllergies = BlocProvider.of<OnboardingBloc>(
        context,
        listen: true,
      ).state.profile.activeAllergies;
    } on FlutterError {
      // No onboarding state above this widget (isolated tests).
    }
    final matchedAllergens = activeRecipe.allergens
        .where(
          (a) => userAllergies.any((ua) => ua.toLowerCase() == a.toLowerCase()),
        )
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text('What you’ll need', style: _sectionTitleStyle(context)),
        ),
        if (matchedAllergens.isNotEmpty) ...[
          SizedBox(height: v(12)),
          Container(
            padding: EdgeInsets.all(v(12)),
            decoration: BoxDecoration(
              color: AppColors.peach,
              borderRadius: BorderRadius.circular(v(18)),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.darkGreen,
                  size: v(20),
                ),
                SizedBox(width: v(10)),
                Expanded(
                  child: Text(
                    'Allergen notice: contains ${matchedAllergens.join(', ')}, '
                    'which you’ve saved as an allergy.',
                    style: TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: AppResponsive.font(context, 13),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        SizedBox(height: v(8)),
        for (var i = 0; i < ingredients.length; i++)
          _RecipeIngredientRow(
            // Names start with a capital (owner request, 2026-12-04).
            name: capitalizeFirst(ingredients[i].name),
            amount: ingredients[i].amount,
            isLast: i == ingredients.length - 1,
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
    final style = TextStyle(
      color: AppColors.darkGreen,
      fontSize: AppResponsive.font(context, 15),
    );
    return Semantics(
      label: amount.isEmpty ? name : '$name, $amount',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.symmetric(
          vertical: AppResponsive.value(context, 12),
        ),
        decoration: BoxDecoration(
          border: isLast
              ? null
              : const Border(bottom: BorderSide(color: AppColors.trackGreen)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(name, style: style)),
            if (amount.isNotEmpty) ...[
              SizedBox(width: AppResponsive.value(context, 12)),
              // The amount hugs the right edge and wraps past half the width.
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * .5,
                ),
                child: Text(
                  amount,
                  textAlign: TextAlign.right,
                  style: style.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Prep 10 · Cook 15 min". The data may already include the words ("Prep
/// 10", "No cook"), so they are only added when missing.
String _recipeTiming(Recipe recipe) {
  String part(String value, String word) {
    final text = value.trim();
    if (text.isEmpty) return '';
    final lower = text.toLowerCase();
    return lower.startsWith(word.toLowerCase()) || lower.startsWith('no ')
        ? text
        : '$word $text';
  }

  return [
    part(recipe.prepTime, 'Prep'),
    part(recipe.cookTime, 'Cook'),
  ].where((p) => p.isNotEmpty).join(' · ');
}

/// "Let's get cooking" with prep/cook time and numbered steps.
class RecipeCookingStepsSection extends StatelessWidget {
  const RecipeCookingStepsSection({super.key, this.recipe});

  final Recipe? recipe;

  @override
  Widget build(BuildContext context) {
    final activeRecipe = recipe ?? fallbackDetailsRecipe;
    final steps = activeRecipe.steps;
    final timing = _recipeTiming(activeRecipe);
    double v(double base) => AppResponsive.value(context, base);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  'Let’s get cooking',
                  style: _sectionTitleStyle(context),
                ),
              ),
            ),
            if (timing.isNotEmpty) ...[
              SizedBox(width: v(8)),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * .45,
                ),
                child: Text(
                  timing,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 14),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
        SizedBox(height: v(16)),
        for (var i = 0; i < steps.length; i++) ...[
          if (i > 0) SizedBox(height: v(18)),
          _RecipeStepRow(
            // Numbered by position (1…n) in the order the data provides,
            // which is step_number order for catalog recipes.
            number: '${i + 1}',
            total: steps.length,
            title: steps[i].title,
            description: steps[i].description,
          ),
        ],
      ],
    );
  }
}

class _RecipeStepRow extends StatelessWidget {
  const _RecipeStepRow({
    required this.number,
    required this.total,
    required this.title,
    required this.description,
  });

  final String number;
  final int total;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final hasTitle = title.trim().isNotEmpty;
    return Semantics(
      label: hasTitle
          ? 'Step $number of $total. $title. $description'
          : 'Step $number of $total. $description',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: v(28),
            height: v(28),
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.softGreen,
              shape: BoxShape.circle,
            ),
            child: Text(
              number,
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 13),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          SizedBox(width: v(16)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Catalog steps have no title; only the instruction shows.
                if (hasTitle) ...[
                  Text(
                    title,
                    style: TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: AppResponsive.font(context, 15),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: v(6)),
                ],
                Text(
                  description,
                  style: TextStyle(
                    color: AppColors.mutedGreen,
                    fontSize: AppResponsive.font(context, 14),
                    height: 1.45,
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

  @override
  Widget build(BuildContext context) {
    final activeRecipe = recipe ?? fallbackDetailsRecipe;
    final mealPlanBloc = _maybeMealPlanBloc(context);

    double v(double base) => AppResponsive.value(context, base);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: v(56),
          child: OutlinedButton.icon(
            onPressed: () {
              if (mealPlanBloc != null) {
                showRecipeAddToPlanSheet(
                  context,
                  recipe: activeRecipe,
                  mealPlanBloc: mealPlanBloc,
                );
              } else {
                AppToast.show(
                  context,
                  message: 'Open Meal Plan from home to schedule recipes.',
                  type: AppToastType.info,
                );
              }
            },
            icon: Icon(Icons.edit_calendar_outlined, size: v(22)),
            label: Text(
              'Add to Meal Plan',
              style: TextStyle(
                fontSize: AppResponsive.font(context, 16),
                fontWeight: FontWeight.w800,
              ),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.darkGreen,
              side: const BorderSide(color: AppColors.borderGreen),
              shape: const StadiumBorder(),
            ),
          ),
        ),
        SizedBox(height: v(12)),
        Text(
          'Review serving, date and meal before confirming. Saving or '
          'planning doesn’t log consumption.',
          style: TextStyle(
            color: AppColors.mutedGreen,
            fontSize: AppResponsive.font(context, 13),
            height: 1.4,
          ),
        ),
      ],
    );
  }
}
