import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_floating_navigation_bar.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';
import '../../domain/entities/recipe.dart';
import '../bloc/recommendations_bloc.dart';
import '../widgets/discover_widgets.dart';

/// Main Discover screen matching Figma node 206:6851.
class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  static const _categories = [
    'All',
    'High Protein',
    'Quick & Easy',
    'Vegetarian',
    'Vegan',
    'Seafood',
  ];

  String _selectedCategory = 'All';

  bool _matchesCategory(Recipe recipe, String category) {
    switch (category) {
      case 'High Protein':
        return recipe.proteinGrams >= 25 ||
            recipe.categories.any((c) => c.toLowerCase().contains('protein'));
      case 'Quick & Easy':
        return recipe.difficulty.toLowerCase() == 'easy' ||
            recipe.categories.any(
              (c) =>
                  c.toLowerCase().contains('quick') ||
                  c.toLowerCase().contains('easy'),
            );
      case 'Vegetarian':
        return recipe.dietaryTags.contains('vegetarian') ||
            recipe.dietaryTags.contains('vegan');
      case 'Vegan':
        return recipe.dietaryTags.contains('vegan');
      case 'Seafood':
        return recipe.allergens.contains('Fish') ||
            recipe.allergens.contains('Shellfish') ||
            recipe.categories.any((c) => c.toLowerCase().contains('seafood')) ||
            recipe.title.toLowerCase().contains('salmon');
      default:
        return true;
    }
  }

  String _preferenceSummary(BuildContext context) {
    try {
      final profile = BlocProvider.of<OnboardingBloc>(
        context,
        listen: true,
      ).state.profile;
      final parts = <String>[];
      final diets = profile.dietaryPreferences
          .where((e) => e != 'No preference')
          .toList();
      if (diets.isNotEmpty) {
        parts.add(diets.join(', '));
      }
      final allergies = profile.activeAllergies;
      if (allergies.isNotEmpty) {
        parts.add('Excludes ${allergies.join(', ')}');
      }
      if (parts.isEmpty) {
        return 'Filtered using your saved food preferences & allergy settings.';
      }
      return 'Filtered for ${parts.join(' · ')}.';
    } catch (_) {
      return 'Uses your saved food preferences & allergy settings.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<RecommendationsBloc, RecommendationsState>(
      builder: (context, state) {
        final featured = state.featuredRecipe;
        final everydayAll = state.recipes
            .where((r) => r.id != featured?.id)
            .toList();
        final everydayRecipes = everydayAll
            .where((r) => _matchesCategory(r, _selectedCategory))
            .toList();
        final headerHeight = AppOverlayScaffold.contentTop(
          context,
          AppResponsive.standardHeaderHeight,
        );
        final prefSummary = _preferenceSummary(context);

        return AppOverlayScaffold(
          header: DiscoverHeader(
            title: 'A little inspiration.',
            subtitle: 'Good food, made for your everyday.',
            savedCount: state.savedRecipes.length,
            onSavedTap: () => context.pushNamed('saved-recipes'),
          ),
          body: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppResponsive.value(context, 20),
              headerHeight + AppResponsive.value(context, 16),
              AppResponsive.value(context, 20),
              AppResponsive.value(context, 100),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DiscoverSearchBar(
                  readOnly: true,
                  onTap: () => context.pushNamed('recipe-search'),
                  onFilterTap: () => context.pushNamed('recipe-search'),
                ),
                SizedBox(height: AppResponsive.value(context, 12)),
                PreferenceNotice(summary: prefSummary),
                SizedBox(height: AppResponsive.value(context, 14)),
                SizedBox(
                  height: AppResponsive.value(context, 36),
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _categories.length,
                    separatorBuilder: (_, _) =>
                        SizedBox(width: AppResponsive.value(context, 8)),
                    itemBuilder: (context, index) {
                      final cat = _categories[index];
                      final selected = cat == _selectedCategory;
                      return ChoiceChip(
                        label: Text(cat),
                        selected: selected,
                        selectedColor: AppColors.green,
                        backgroundColor: Colors.white,
                        checkmarkColor: Colors.white,
                        labelStyle: TextStyle(
                          color: selected ? Colors.white : AppColors.darkGreen,
                          fontSize: AppResponsive.font(context, 12),
                          fontWeight: FontWeight.w700,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(100),
                          side: BorderSide(
                            color: selected
                                ? AppColors.green
                                : const Color(0xFFDCE1D2),
                          ),
                        ),
                        onSelected: (_) {
                          setState(() => _selectedCategory = cat);
                        },
                      );
                    },
                  ),
                ),
                SizedBox(height: AppResponsive.value(context, 20)),
                if (featured != null) ...[
                  FeaturedRecipeCard(
                    recipe: featured,
                    onTap: () {
                      context.read<RecommendationsBloc>().add(
                        RecipeDetailsRequested(featured.id),
                      );
                      context.pushNamed(
                        'recipe-details',
                        queryParameters: {'id': featured.id},
                      );
                    },
                    onSaveTap: () {
                      context.read<RecommendationsBloc>().add(
                        RecipeSaveToggled(featured.id),
                      );
                      AppToast.show(
                        context,
                        message: featured.isSaved
                            ? 'Removed from saved recipes'
                            : 'Saved to favorites',
                        type: AppToastType.success,
                      );
                    },
                  ),
                  SizedBox(height: AppResponsive.value(context, 24)),
                ],
                if (everydayAll.isNotEmpty) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Everyday recipes',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: const Color(0xFF203E30),
                            fontSize: AppResponsive.font(context, 17),
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => context.pushNamed('recipe-search'),
                        borderRadius: BorderRadius.circular(100),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: AppResponsive.value(context, 8),
                            vertical: AppResponsive.value(context, 4),
                          ),
                          child: Text(
                            'See all',
                            style: TextStyle(
                              color: AppColors.green,
                              fontSize: AppResponsive.font(context, 13),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: AppResponsive.value(context, 12)),
                  if (everydayRecipes.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(AppResponsive.value(context, 18)),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFDCE1D2)),
                      ),
                      child: Column(
                        children: [
                          Text(
                            'No everyday recipes in "$_selectedCategory"',
                            style: TextStyle(
                              color: AppColors.darkGreen,
                              fontSize: AppResponsive.font(context, 14),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: AppResponsive.value(context, 6)),
                          TextButton(
                            onPressed: () {
                              setState(() => _selectedCategory = 'All');
                            },
                            child: const Text('Show all categories'),
                          ),
                        ],
                      ),
                    )
                  else
                    ...everydayRecipes.map((recipe) {
                      return EverydayRecipeCard(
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
                      );
                    }),
                  SizedBox(height: AppResponsive.value(context, 16)),
                ],
                ChatWithAiBanner(onTap: () => context.pushNamed('ai-chat')),
                SizedBox(height: AppResponsive.value(context, 32)),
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
