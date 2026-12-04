import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../nutrition/domain/entities/food_nutrition_item.dart';
import '../widgets/add_food_entry_widgets.dart';
import '../../../../core/widgets/app_flow_header.dart';

/// Everything the full results screen needs from Add Manually. The results
/// are the ones Add Manually already found, so the search behaves the same;
/// [onToggleFavorite] is Add Manually's own favourite action and returns the
/// updated favourite ids.
class FoodSearchResultsArgs {
  const FoodSearchResultsArgs({
    required this.results,
    required this.favoriteIds,
    required this.onToggleFavorite,
    this.query = '',
    this.selectedId,
    this.favoritesOnly = false,
  });

  final List<FoodNutritionItem> results;
  final Set<String> favoriteIds;
  final Future<Set<String>> Function(String foodId) onToggleFavorite;
  final String query;
  final String? selectedId;
  final bool favoritesOnly;
}

/// Full list of food search results opened from Add Manually's "Show all N
/// results". Tapping a food selects it and returns it to Add Manually.
class FoodSearchResultsScreen extends StatefulWidget {
  const FoodSearchResultsScreen({super.key, this.args});

  /// Null when the route is opened without Add Manually (for example from a
  /// restored web URL); the screen then explains that and offers Back.
  final FoodSearchResultsArgs? args;

  static const double headerHeight = 140;

  @override
  State<FoodSearchResultsScreen> createState() =>
      _FoodSearchResultsScreenState();
}

class _FoodSearchResultsScreenState extends State<FoodSearchResultsScreen> {
  late Set<String> _favoriteIds = widget.args?.favoriteIds ?? const {};

  void _goBack([FoodNutritionItem? selected]) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop(selected);
    } else {
      Navigator.maybePop(context, selected);
    }
  }

  Future<void> _toggleFavorite(String foodId) async {
    final args = widget.args;
    if (args == null) return;
    final updated = await args.onToggleFavorite(foodId);
    if (!mounted) return;
    setState(() => _favoriteIds = updated);
  }

  String get _subtitle {
    final args = widget.args;
    if (args == null) return 'Results unavailable';
    final count = args.results.length;
    final noun = count == 1 ? 'food' : 'foods';
    final query = args.query.trim();
    if (args.favoritesOnly) return '$count favorite $noun';
    return query.isEmpty ? '$count $noun' : '$count $noun for "$query"';
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: AppOverlayScaffold(
        header: AppFlowHeader(
          title: 'All results',
          subtitle: _subtitle,
          backLabel: 'Back',
          bodyHeight: FoodSearchResultsScreen.headerHeight,
          onBack: _goBack,
        ),
        body: _buildBody(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final args = widget.args;
    final top =
        AppOverlayScaffold.contentTop(
          context,
          FoodSearchResultsScreen.headerHeight,
        ) +
        v(22);
    final padding = EdgeInsets.fromLTRB(
      v(20),
      top,
      v(20),
      MediaQuery.paddingOf(context).bottom + v(24),
    );

    if (args == null || args.results.isEmpty) {
      return SingleChildScrollView(
        padding: padding,
        child: AddFoodEmptyResults(
          message: args == null
              ? 'These results are no longer available'
              : 'No matching foods',
          hint: 'Go back to Add Manually to search again.',
          action: TextButton(
            onPressed: _goBack,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.darkGreen,
              minimumSize: Size(0, v(44)),
            ),
            child: const Text('Back to search'),
          ),
        ),
      );
    }

    final results = args.results;
    return ListView.separated(
      padding: padding,
      itemCount: results.length + 1,
      separatorBuilder: (_, _) => SizedBox(height: v(12)),
      itemBuilder: (context, index) {
        if (index == 0) {
          return const AddFoodCaption(
            'Food database · Estimates per 100 g · Tap a food to select it',
          );
        }
        final item = results[index - 1];
        return AddFoodResultRow(
          item: item,
          selected: item.id == args.selectedId,
          favorite: _favoriteIds.contains(item.id),
          onSelect: () => _goBack(item),
          onToggleFavorite: () => _toggleFavorite(item.id),
        );
      },
    );
  }
}
