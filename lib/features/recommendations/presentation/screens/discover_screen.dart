import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_floating_navigation_bar.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';
import '../../domain/entities/recipe.dart';
import '../bloc/recommendations_bloc.dart';
import '../widgets/discover_widgets.dart';

/// Discover tab (Figma "Discover Home", 206:6851). The pushed "Discover"
/// variant (206:8691, Back and no navigation) is not built until a flow opens
/// it.
class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  /// Recipe cards shown under the featured recipe before "See all recipes".
  static const int previewCount = 2;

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

  /// Floating "Chat with AI" shows its label near the top and while
  /// scrolling up, and collapses to its icon while scrolling down.
  bool _chatExpanded = true;

  bool _onBodyScroll(ScrollUpdateNotification notification) {
    final metrics = notification.metrics;
    if (notification.depth != 0 || metrics.axis != Axis.vertical) {
      return false;
    }
    final delta = notification.scrollDelta ?? 0;
    final bool expanded;
    if (metrics.pixels <= AppResponsive.value(context, 24)) {
      expanded = true;
    } else if (delta > 2) {
      expanded = false;
    } else if (delta < -2) {
      expanded = true;
    } else {
      return false;
    }
    if (expanded != _chatExpanded) setState(() => _chatExpanded = expanded);
    return false;
  }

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
        return 'Filtered by your saved preferences and each recipe’s listed ingredients.';
      }
      return 'Filtered for ${parts.join(' · ')}.';
    } catch (_) {
      return 'Filtered by your saved preferences and each recipe’s listed ingredients.';
    }
  }

  void _push(String name, {Map<String, String> query = const {}}) =>
      GoRouter.maybeOf(context)?.pushNamed(name, queryParameters: query);

  void _openRecipe(Recipe recipe) {
    context.read<RecommendationsBloc>().add(RecipeDetailsRequested(recipe.id));
    _push('recipe-details', query: {'id': recipe.id});
  }

  // The bookmark icon shows the new state; no toast (see design notes).
  void _toggleSaved(Recipe recipe) =>
      context.read<RecommendationsBloc>().add(RecipeSaveToggled(recipe.id));

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<RecommendationsBloc, RecommendationsState>(
      builder: (context, state) => AppOverlayScaffold(
        header: DiscoverHeader(
          title: 'A little inspiration.',
          subtitle: 'Good food, made for your everyday.',
          height: DiscoverHeader.discoverHeight,
          savedCount: state.savedRecipes.length,
          onSavedTap: () => _push('saved-recipes'),
        ),
        body: NotificationListener<ScrollUpdateNotification>(
          onNotification: _onBodyScroll,
          child: _buildBody(context, state),
        ),
        foregrounds: [
          // Floating "Chat with AI", always visible above the navigation;
          // it collapses to its icon while scrolling down.
          Positioned(
            right: AppResponsive.value(context, 20),
            bottom: _chatBottom(context),
            child: ChatWithAiBanner(
              floating: true,
              expanded: _chatExpanded,
              onTap: () => _push('ai-chat'),
            ),
          ),
          Positioned(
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
                  case 3:
                    context.go('/progress');
                  case 4:
                    context.go('/profile');
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Distance of the floating chat action from the bottom: above the
  /// navigation bar (60 at the reference width) with a 12 gap.
  static double _chatBottom(BuildContext context) =>
      AppFloatingNavigationBar.bottomOffset(context) +
      AppResponsive.value(context, 60 + 12);

  Widget _buildBody(BuildContext context, RecommendationsState state) {
    double v(double base) => AppResponsive.value(context, base);
    final featured = state.featuredRecipe;
    final matching = state.recipes
        .where((r) => r.id != featured?.id)
        .where((r) => _matchesCategory(r, _selectedCategory))
        .toList();
    final preview = matching.take(DiscoverScreen.previewCount).toList();
    final loading =
        state.recipes.isEmpty &&
        (state.status == RecommendationsStatus.initial ||
            state.status == RecommendationsStatus.loading);
    final failed =
        state.recipes.isEmpty && state.status == RecommendationsStatus.failure;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        v(20),
        AppOverlayScaffold.contentTop(context, DiscoverHeader.discoverHeight) +
            v(21),
        v(20),
        // Room for the navigation bar and the floating chat action.
        _chatBottom(context) + v(52 + 24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DiscoverSearchBar(
            readOnly: true,
            onTap: () => _push('recipe-search'),
            onFilterTap: () => _push('recipe-search'),
          ),
          SizedBox(height: v(18)),
          PreferenceNotice(summary: _preferenceSummary(context)),
          SizedBox(height: v(16)),
          DiscoverCategoryChips(
            categories: _categories,
            selected: _selectedCategory,
            onSelected: (category) =>
                setState(() => _selectedCategory = category),
          ),
          SizedBox(height: v(22)),
          Semantics(
            header: true,
            child: Text(
              'You might like these Meals',
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 20),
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
              title: 'Couldn’t load recommendations',
              message: 'Check your connection and try again.',
              actionLabel: 'Try again',
              onAction: () => context.read<RecommendationsBloc>().add(
                const RecommendationsStarted(),
              ),
            )
          else if (featured == null && state.recipes.isEmpty)
            const DiscoverStatusMessage(
              title: 'No recipes match your preferences yet',
              message: 'Try the search to explore more recipes.',
            )
          else ...[
            if (featured != null)
              FeaturedRecipeCard(
                recipe: featured,
                onTap: () => _openRecipe(featured),
                onSaveTap: () => _toggleSaved(featured),
              ),
            if (preview.isEmpty && _selectedCategory != 'All') ...[
              SizedBox(height: v(20)),
              DiscoverStatusMessage(
                title: 'No more "$_selectedCategory" recipes here',
                actionLabel: 'Show all categories',
                onAction: () => setState(() => _selectedCategory = 'All'),
              ),
            ],
            for (final recipe in preview) ...[
              SizedBox(
                height: v(
                  featured != null && recipe == preview.first ? 20 : 14,
                ),
              ),
              EverydayRecipeCard(
                recipe: recipe,
                onTap: () => _openRecipe(recipe),
                onSaveTap: () => _toggleSaved(recipe),
              ),
            ],
            if (matching.length > preview.length) ...[
              SizedBox(height: v(16)),
              DiscoverSeeAllLink(onTap: () => _push('recipe-search')),
            ],
          ],
        ],
      ),
    );
  }
}
