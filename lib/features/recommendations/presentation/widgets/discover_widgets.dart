import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../domain/entities/recipe.dart';

// Discover sections, matching the Figma "Discover Home" frame (206:6851) at
// the 390 reference width. See
// docs/figma/recommendations/discover-home/design-notes.md. Recipe Search and
// Saved Recipes reuse the header, search bar and recipe card.

/// Left-aligned green header: "NutriVision" (or "‹ Back"), an optional
/// "Saved recipes" link, title and subtitle.
class DiscoverHeader extends StatelessWidget {
  const DiscoverHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.onSavedTap,
    this.savedCount = 0,
    this.showBack = false,
    this.onBackTap,
    this.backLabel = 'Back',
    this.savedSelected = false,
    this.height = AppResponsive.standardHeaderHeight,
  });

  /// Discover tab header height below the status bar (the 171 Figma header).
  static const double discoverHeight = 125;

  final String title;
  final String subtitle;
  final VoidCallback? onSavedTap;
  final int savedCount;
  final bool showBack;
  final VoidCallback? onBackTap;

  /// Back link text, e.g. "Discover" on Saved Recipes.
  final String backLabel;

  /// Shows "Saved recipes" as the current page: filled icon, not a link.
  final bool savedSelected;

  /// Height below the status bar at the 390 reference width.
  final double height;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final radius = Radius.circular(AppResponsive.value(context, 48));
    final labelStyle = TextStyle(
      color: Colors.white,
      fontSize: AppResponsive.font(context, 15),
      fontWeight: FontWeight.w700,
    );

    // Fixed-height header: text scales with the system setting up to 1.15.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Container(
        width: double.infinity,
        height: topInset + AppResponsive.value(context, height),
        padding: EdgeInsets.fromLTRB(
          AppResponsive.value(context, 20),
          topInset + AppResponsive.value(context, 2),
          AppResponsive.value(context, 20),
          AppResponsive.value(context, 22),
        ),
        decoration: BoxDecoration(
          color: AppColors.green,
          borderRadius: BorderRadius.only(
            bottomLeft: radius,
            bottomRight: radius,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: AppResponsive.value(context, 40),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Both sides shrink with an ellipsis instead of overflowing
                  // with wide fonts or large text.
                  Flexible(
                    child: showBack
                        ? _HeaderLink(
                            label: backLabel,
                            semanticsLabel: backLabel == 'Back'
                                ? 'Back'
                                : 'Back to $backLabel',
                            icon: Icons.chevron_left_rounded,
                            style: labelStyle,
                            onTap:
                                onBackTap ??
                                () => Navigator.of(context).maybePop(),
                          )
                        : Text(
                            'NutriVision',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: labelStyle,
                          ),
                  ),
                  SizedBox(width: AppResponsive.value(context, 12)),
                  if (onSavedTap != null || savedSelected)
                    Flexible(
                      child: _HeaderLink(
                        label: 'Saved recipes',
                        semanticsLabel: savedSelected
                            ? 'Saved recipes, current page'
                            : savedCount > 0
                            ? 'Saved recipes, $savedCount saved'
                            : 'Saved recipes',
                        icon: savedSelected
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_outline_rounded,
                        style: labelStyle.copyWith(fontWeight: FontWeight.w600),
                        onTap: savedSelected ? null : onSavedTap,
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Align(
                alignment: Alignment.bottomLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          title,
                          maxLines: 1,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: AppResponsive.font(context, 30),
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                          ),
                        ),
                      ),
                      SizedBox(height: AppResponsive.value(context, 8)),
                      Text(
                        subtitle,
                        maxLines: 1,
                        style: TextStyle(
                          color: AppColors.softGreen,
                          fontSize: AppResponsive.font(context, 14),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderLink extends StatelessWidget {
  const _HeaderLink({
    required this.label,
    required this.semanticsLabel,
    required this.icon,
    required this.style,
    required this.onTap,
  });

  final String label;
  final String semanticsLabel;
  final IconData icon;
  final TextStyle style;

  /// Null shows a static label (the current page).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: semanticsLabel,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: AppResponsive.value(context, 40),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: AppResponsive.value(context, 2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  color: Colors.white,
                  size: AppResponsive.value(context, 22),
                ),
                SizedBox(width: AppResponsive.value(context, 6)),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// White pill search bar with a search icon and an optional filter action.
class DiscoverSearchBar extends StatelessWidget {
  const DiscoverSearchBar({
    super.key,
    this.hintText = 'Search recipes or ingredients',
    this.controller,
    this.onTap,
    this.onChanged,
    this.readOnly = false,
    this.onFilterTap,
  });

  final String hintText;
  final TextEditingController? controller;
  final VoidCallback? onTap;
  final ValueChanged<String>? onChanged;
  final bool readOnly;
  final VoidCallback? onFilterTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: AppResponsive.value(context, 48)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 30)),
        border: Border.all(color: AppColors.borderGreen),
      ),
      padding: EdgeInsets.only(
        left: AppResponsive.value(context, 18),
        right: AppResponsive.value(context, onFilterTap == null ? 18 : 6),
      ),
      child: Row(
        children: [
          Icon(
            Icons.search_rounded,
            color: AppColors.darkGreen,
            size: AppResponsive.value(context, 24),
          ),
          SizedBox(width: AppResponsive.value(context, 12)),
          Expanded(
            child: TextField(
              controller: controller,
              readOnly: readOnly,
              onTap: onTap,
              onChanged: onChanged,
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 15),
              ),
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: TextStyle(
                  color: AppColors.mutedGreen,
                  fontSize: AppResponsive.font(context, 15),
                ),
                isDense: true,
                filled: false,
                contentPadding: EdgeInsets.symmetric(
                  vertical: AppResponsive.value(context, 12),
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
              ),
            ),
          ),
          if (onFilterTap != null)
            IconButton(
              tooltip: 'Search filters',
              onPressed: onFilterTap,
              icon: Icon(
                Icons.tune_rounded,
                color: AppColors.darkGreen,
                size: AppResponsive.value(context, 24),
              ),
            ),
        ],
      ),
    );
  }
}

/// Small reassurance line about preference and allergy filtering.
class PreferenceNotice extends StatelessWidget {
  const PreferenceNotice({super.key, this.summary});

  final String? summary;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.verified_user_outlined,
          color: AppColors.darkGreen,
          size: AppResponsive.value(context, 18),
        ),
        SizedBox(width: AppResponsive.value(context, 10)),
        Expanded(
          child: Text(
            summary ??
                'Filtered by your saved preferences and each recipe’s listed ingredients.',
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 13),
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}

/// Recipe photo with an icon fallback (no local images; see the meal image
/// decision in the project notes).
class _RecipePhoto extends StatelessWidget {
  const _RecipePhoto({
    required this.imageUrl,
    required this.width,
    required this.height,
    required this.radius,
  });

  final String imageUrl;
  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    Widget fallback() => Container(
      color: AppColors.softGreen,
      alignment: Alignment.center,
      child: Icon(
        Icons.restaurant_rounded,
        size: AppResponsive.value(context, 36),
        color: AppColors.green.withValues(alpha: .6),
      ),
    );
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(
          AppResponsive.value(context, radius),
        ),
        child: SizedBox(
          width: width == null
              ? double.infinity
              : AppResponsive.value(context, width!),
          height: AppResponsive.value(context, height),
          child: AppNetworkImage(
            url: imageUrl,
            placeholder: const ColoredBox(color: AppColors.softGreen),
            fallback: fallback(),
          ),
        ),
      ),
    );
  }
}

/// White circular bookmark toggle with a label that names the recipe and
/// its saved state.
class RecipeBookmarkButton extends StatelessWidget {
  const RecipeBookmarkButton({
    super.key,
    required this.recipe,
    required this.onPressed,
  });

  final Recipe recipe;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final size = AppResponsive.value(context, 36);
    return Semantics(
      button: true,
      toggled: recipe.isSaved,
      label: recipe.isSaved
          ? 'Remove ${recipe.title} from saved recipes'
          : 'Save ${recipe.title}',
      excludeSemantics: true,
      child: SizedBox(
        width: AppResponsive.value(context, 44),
        height: AppResponsive.value(context, 44),
        child: Center(
          // Saved: lime circle with a checked bookmark (Figma Saved Recipes);
          // the icon shape also differs, so the state is not colour alone.
          child: Material(
            color: recipe.isSaved ? AppColors.lime : Colors.white,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: SizedBox(
                width: size,
                height: size,
                child: Icon(
                  recipe.isSaved
                      ? Icons.bookmark_added_outlined
                      : Icons.bookmark_outline_rounded,
                  color: AppColors.darkGreen,
                  size: AppResponsive.value(context, 20),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

TextStyle _recipeMetaStyle(BuildContext context) => TextStyle(
  color: AppColors.mutedGreen,
  fontSize: AppResponsive.font(context, 13),
);

TextStyle _recipeNutritionStyle(BuildContext context) => TextStyle(
  color: AppColors.darkGreen,
  fontSize: AppResponsive.font(context, 15),
  fontWeight: FontWeight.w700,
);

String _recipeNutrition(Recipe recipe) =>
    'Est. ${recipe.calories} kcal · ${recipe.protein} protein';

/// "30 min · Easy"; the difficulty is not repeated when the time label
/// already includes it.
String _recipeMeta(Recipe recipe) {
  final time = recipe.totalTime.trim();
  final difficulty = recipe.difficulty.trim();
  if (difficulty.isEmpty ||
      time.toLowerCase().contains(difficulty.toLowerCase())) {
    return time;
  }
  return '$time · $difficulty';
}

/// Title and, when known, time · difficulty for semantic labels.
String _recipeLabel(Recipe recipe) => [
  recipe.title,
  _recipeMeta(recipe),
].where((part) => part.isNotEmpty).join(', ');

/// Large featured recipe card: photo, title, bookmark, time · difficulty,
/// calories · protein and tagline.
class FeaturedRecipeCard extends StatelessWidget {
  const FeaturedRecipeCard({
    super.key,
    required this.recipe,
    required this.onTap,
    required this.onSaveTap,
  });

  final Recipe recipe;
  final VoidCallback onTap;
  final VoidCallback onSaveTap;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Material(
      color: AppColors.surfaceGreen,
      borderRadius: BorderRadius.circular(v(28)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(v(10), v(10), v(10), v(14)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _RecipePhoto(
                imageUrl: recipe.imageUrl,
                width: null,
                height: 175,
                radius: 18,
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(v(4), v(10), 0, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Semantics(
                            button: true,
                            label:
                                '${_recipeLabel(recipe)}, '
                                '${_recipeNutrition(recipe)}. Open recipe',
                            excludeSemantics: true,
                            child: Text(
                              recipe.title,
                              style: TextStyle(
                                color: AppColors.darkGreen,
                                fontSize: AppResponsive.font(context, 21),
                                fontWeight: FontWeight.w800,
                                height: 1.2,
                              ),
                            ),
                          ),
                        ),
                        RecipeBookmarkButton(
                          recipe: recipe,
                          onPressed: onSaveTap,
                        ),
                      ],
                    ),
                    ExcludeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_recipeMeta(recipe).isNotEmpty) ...[
                            Text(
                              _recipeMeta(recipe),
                              style: _recipeMetaStyle(context),
                            ),
                            SizedBox(height: v(8)),
                          ],
                          Text(
                            _recipeNutrition(recipe),
                            style: _recipeNutritionStyle(context),
                          ),
                          if (recipe.tagline.isNotEmpty) ...[
                            SizedBox(height: v(8)),
                            Text(
                              recipe.tagline,
                              style: _recipeMetaStyle(context),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Horizontal recipe card: photo on the left, title with bookmark, time ·
/// difficulty, and calories · protein.
class EverydayRecipeCard extends StatelessWidget {
  const EverydayRecipeCard({
    super.key,
    required this.recipe,
    required this.onTap,
    required this.onSaveTap,
  });

  final Recipe recipe;
  final VoidCallback onTap;
  final VoidCallback onSaveTap;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Material(
      color: AppColors.surfaceGreen,
      borderRadius: BorderRadius.circular(v(28)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(v(10)),
          child: Row(
            children: [
              _RecipePhoto(
                imageUrl: recipe.imageUrl,
                width: 96,
                height: 130,
                radius: 18,
              ),
              SizedBox(width: v(12)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(top: v(10)),
                            child: Semantics(
                              button: true,
                              label:
                                  '${_recipeLabel(recipe)}, '
                                  '${_recipeNutrition(recipe)}. Open recipe',
                              excludeSemantics: true,
                              child: Text(
                                recipe.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppColors.darkGreen,
                                  fontSize: AppResponsive.font(context, 16),
                                  fontWeight: FontWeight.w800,
                                  height: 1.2,
                                ),
                              ),
                            ),
                          ),
                        ),
                        RecipeBookmarkButton(
                          recipe: recipe,
                          onPressed: onSaveTap,
                        ),
                      ],
                    ),
                    SizedBox(height: v(8)),
                    ExcludeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_recipeMeta(recipe).isNotEmpty) ...[
                            Text(
                              _recipeMeta(recipe),
                              style: _recipeMetaStyle(context),
                            ),
                            SizedBox(height: v(8)),
                          ],
                          Text(
                            _recipeNutrition(recipe),
                            style: _recipeNutritionStyle(context).copyWith(
                              fontSize: AppResponsive.font(context, 14),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Chat with AI" primary pill with a lime ✦ circle. With [floating] it
/// shrink-wraps its label and casts a shadow, for use as a floating action
/// above the bottom navigation; a floating banner that is not [expanded]
/// animates down to the ✦ circle alone.
class ChatWithAiBanner extends StatelessWidget {
  const ChatWithAiBanner({
    super.key,
    required this.onTap,
    this.floating = false,
    this.expanded = true,
  });

  final VoidCallback onTap;
  final bool floating;

  /// Floating only: false collapses the pill to its icon circle.
  final bool expanded;

  static const Duration _resizeDuration = Duration(milliseconds: 220);

  @override
  Widget build(BuildContext context) {
    final circle = AppResponsive.value(context, 40);
    final label = Text(
      'Chat with AI',
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: AppColors.lime,
        fontSize: AppResponsive.font(context, floating ? 16 : 17),
        fontWeight: FontWeight.w800,
      ),
    );
    return Semantics(
      button: true,
      label: 'Chat with AI',
      hint: 'Opens the AI nutrition assistant',
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: AppColors.green,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        elevation: floating ? 6 : 0,
        shadowColor: AppColors.darkGreen.withValues(alpha: .45),
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: AppResponsive.value(context, 52),
            child: Padding(
              padding: EdgeInsets.only(
                left: AppResponsive.value(context, floating ? 6 : 20),
                right: AppResponsive.value(context, 6),
              ),
              child: Row(
                mainAxisSize: floating ? MainAxisSize.min : MainAxisSize.max,
                children: [
                  if (floating)
                    // Grows from / shrinks into the circle: width and opacity
                    // follow the same 0–1 value.
                    Flexible(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: expanded ? 1 : 0),
                        duration: _resizeDuration,
                        curve: Curves.easeOutCubic,
                        child: Padding(
                          padding: EdgeInsets.only(
                            left: AppResponsive.value(context, 14),
                            right: AppResponsive.value(context, 12),
                          ),
                          child: label,
                        ),
                        builder: (context, t, child) => ClipRect(
                          child: Align(
                            key: const ValueKey('chatWithAiLabel'),
                            alignment: Alignment.centerLeft,
                            widthFactor: t,
                            child: Opacity(opacity: t, child: child),
                          ),
                        ),
                      ),
                    )
                  else
                    Expanded(child: label),
                  Container(
                    width: circle,
                    height: circle,
                    decoration: const BoxDecoration(
                      color: AppColors.lime,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.auto_awesome_outlined,
                      color: AppColors.green,
                      size: AppResponsive.value(context, 20),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Horizontal category filter chips (not in the Figma frame; kept by owner
/// decision). Selection is shown by fill and a bold label.
class DiscoverCategoryChips extends StatelessWidget {
  const DiscoverCategoryChips({
    super.key,
    required this.categories,
    required this.selected,
    required this.onSelected,
  });

  final List<String> categories;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final category in categories) ...[
            if (category != categories.first)
              SizedBox(width: AppResponsive.value(context, 8)),
            Semantics(
              button: true,
              selected: category == selected,
              label: '$category recipes',
              excludeSemantics: true,
              child: Material(
                color: category == selected ? AppColors.green : Colors.white,
                shape: StadiumBorder(
                  side: BorderSide(
                    color: category == selected
                        ? AppColors.green
                        : AppColors.borderGreen,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onSelected(category),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: AppResponsive.value(context, 40),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: AppResponsive.value(context, 16),
                      ),
                      child: Center(
                        widthFactor: 1,
                        child: Text(
                          category,
                          style: TextStyle(
                            color: category == selected
                                ? AppColors.cream
                                : AppColors.darkGreen,
                            fontSize: AppResponsive.font(context, 14),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Outline pill that opens the full recipe search.
class DiscoverSeeAllLink extends StatelessWidget {
  const DiscoverSeeAllLink({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: AppResponsive.value(context, 48)),
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.darkGreen,
          backgroundColor: AppColors.cream,
          side: const BorderSide(color: AppColors.borderGreen),
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                'See all recipes',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 15),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            SizedBox(width: AppResponsive.value(context, 6)),
            Icon(
              Icons.arrow_forward_rounded,
              size: AppResponsive.value(context, 18),
            ),
          ],
        ),
      ),
    );
  }
}

/// Loading, failure or empty message for the recommendations list.
class DiscoverStatusMessage extends StatelessWidget {
  const DiscoverStatusMessage({
    super.key,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(AppResponsive.value(context, 20)),
      decoration: BoxDecoration(
        color: AppColors.surfaceGreen,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 28)),
      ),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 16),
              fontWeight: FontWeight.w800,
            ),
          ),
          if (message != null) ...[
            SizedBox(height: AppResponsive.value(context, 4)),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.mutedGreen,
                fontSize: AppResponsive.font(context, 13),
              ),
            ),
          ],
          if (actionLabel != null && onAction != null) ...[
            SizedBox(height: AppResponsive.value(context, 8)),
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.darkGreen,
                minimumSize: Size(0, AppResponsive.value(context, 44)),
              ),
              child: Text(
                actionLabel!,
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 14),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
