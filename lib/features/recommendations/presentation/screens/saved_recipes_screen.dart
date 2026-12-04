import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_floating_navigation_bar.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../domain/entities/recipe.dart';
import '../bloc/recommendations_bloc.dart';
import '../widgets/discover_widgets.dart';

/// Order of the saved list. [recent] keeps the repository order (most
/// recently saved first).
enum SavedRecipesSort {
  recent('Recently saved'),
  name('Name A–Z'),
  calories('Lowest calories');

  const SavedRecipesSort(this.label);

  final String label;
}

/// Saved Recipes (Figma "Saved Recipes", 206:6540): search and sort the
/// bookmarked recipes; the first is shown as a featured card.
class SavedRecipesScreen extends StatefulWidget {
  const SavedRecipesScreen({super.key});

  /// Header height below the status bar at the 390 reference width (the 162
  /// Figma header).
  static const double headerHeight = 120;

  @override
  State<SavedRecipesScreen> createState() => _SavedRecipesScreenState();
}

class _SavedRecipesScreenState extends State<SavedRecipesScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  SavedRecipesSort _sort = SavedRecipesSort.recent;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  RecommendationsBloc get _bloc => context.read<RecommendationsBloc>();

  List<Recipe> _visible(List<Recipe> saved) {
    final q = _query.trim().toLowerCase();
    final matches = q.isEmpty
        ? List<Recipe>.of(saved)
        : saved
              .where(
                (r) =>
                    r.title.toLowerCase().contains(q) ||
                    r.description.toLowerCase().contains(q) ||
                    r.ingredients.any((i) => i.name.toLowerCase().contains(q)),
              )
              .toList();
    switch (_sort) {
      case SavedRecipesSort.recent:
        break;
      case SavedRecipesSort.name:
        matches.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
      case SavedRecipesSort.calories:
        matches.sort((a, b) => a.calories.compareTo(b.calories));
    }
    return matches;
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  void _goToDiscover() {
    final router = GoRouter.maybeOf(context);
    if (router == null) {
      Navigator.maybePop(context);
    } else if (router.canPop()) {
      router.pop();
    } else {
      router.go('/discover');
    }
  }

  void _openRecipe(Recipe recipe) {
    _bloc.add(RecipeDetailsRequested(recipe.id));
    GoRouter.maybeOf(
      context,
    )?.pushNamed('recipe-details', queryParameters: {'id': recipe.id});
  }

  // The card leaves the list, which shows the change; no toast.
  void _unsave(Recipe recipe) => _bloc.add(RecipeSaveToggled(recipe.id));

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<RecommendationsBloc, RecommendationsState>(
      builder: (context, state) => AppOverlayScaffold(
        header: DiscoverHeader(
          showBack: true,
          backLabel: 'Discover',
          onBackTap: _goToDiscover,
          savedSelected: true,
          title: 'Your little recipe book.',
          subtitle: 'The good ones, ready when you are.',
          height: SavedRecipesScreen.headerHeight,
        ),
        body: _buildBody(context, state),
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

  Widget _buildBody(BuildContext context, RecommendationsState state) {
    double v(double base) => AppResponsive.value(context, base);
    final saved = state.savedRecipes;
    final visible = _visible(saved);
    final loading =
        saved.isEmpty &&
        state.recipes.isEmpty &&
        (state.status == RecommendationsStatus.initial ||
            state.status == RecommendationsStatus.loading);
    final failed =
        saved.isEmpty &&
        state.recipes.isEmpty &&
        state.status == RecommendationsStatus.failure;

    final Widget content;
    if (loading) {
      content = Padding(
        padding: EdgeInsets.all(v(24)),
        child: const Center(
          child: CircularProgressIndicator(color: AppColors.green),
        ),
      );
    } else if (failed) {
      content = DiscoverStatusMessage(
        title: 'Couldn’t load saved recipes',
        message: 'Check your connection and try again.',
        actionLabel: 'Try again',
        onAction: () => _bloc.add(const RecommendationsStarted()),
      );
    } else if (saved.isEmpty) {
      content = DiscoverStatusMessage(
        title: 'No saved recipes yet',
        message: 'Tap the bookmark on any recipe in Discover to keep it here.',
        actionLabel: 'Explore recipes',
        onAction: _goToDiscover,
      );
    } else if (visible.isEmpty) {
      content = DiscoverStatusMessage(
        title: 'No saved recipes match “${_query.trim()}”',
        actionLabel: 'Clear search',
        onAction: _clearSearch,
      );
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < visible.length; i++) ...[
            if (i > 0) SizedBox(height: v(20)),
            if (i == 0)
              FeaturedRecipeCard(
                recipe: visible[i],
                onTap: () => _openRecipe(visible[i]),
                onSaveTap: () => _unsave(visible[i]),
              )
            else
              EverydayRecipeCard(
                recipe: visible[i],
                onTap: () => _openRecipe(visible[i]),
                onSaveTap: () => _unsave(visible[i]),
              ),
          ],
        ],
      );
    }

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        v(20),
        AppOverlayScaffold.contentTop(
              context,
              SavedRecipesScreen.headerHeight,
            ) +
            v(20),
        v(20),
        AppFloatingNavigationBar.bottomOffset(context) + v(96),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (saved.isNotEmpty) ...[
            DiscoverSearchBar(
              controller: _searchController,
              hintText: 'Search saved recipes',
              onChanged: (value) => setState(() => _query = value),
            ),
            SizedBox(height: v(22)),
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      '${visible.length} saved '
                      '${visible.length == 1 ? 'recipe' : 'recipes'}',
                      style: TextStyle(
                        color: AppColors.darkGreen,
                        fontSize: AppResponsive.font(context, 21),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: v(8)),
                _SortMenu(
                  value: _sort,
                  onSelected: (sort) => setState(() => _sort = sort),
                ),
              ],
            ),
            SizedBox(height: v(16)),
          ],
          content,
        ],
      ),
    );
  }
}

/// "Recently saved ↓" control that opens the sort options.
class _SortMenu extends StatelessWidget {
  const _SortMenu({required this.value, required this.onSelected});

  final SavedRecipesSort value;
  final ValueChanged<SavedRecipesSort> onSelected;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return PopupMenuButton<SavedRecipesSort>(
      tooltip: 'Sort saved recipes, ${value.label}',
      initialValue: value,
      onSelected: onSelected,
      color: AppColors.cream,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(v(18))),
      itemBuilder: (_) => [
        for (final option in SavedRecipesSort.values)
          PopupMenuItem(
            value: option,
            child: Text(
              option.label,
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 15),
                fontWeight: option == value ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
      ],
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: v(44)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value.label,
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 15),
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(width: v(4)),
            Icon(
              Icons.arrow_downward_rounded,
              color: AppColors.darkGreen,
              size: v(16),
            ),
          ],
        ),
      ),
    );
  }
}
