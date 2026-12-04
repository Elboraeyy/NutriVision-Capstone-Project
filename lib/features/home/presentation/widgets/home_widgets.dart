part of '../screens/home_screen.dart';

// Layout metrics from the Figma Home frame (206:7848) at the 390 reference
// width, measured below the system status bar.
const double _kHomeHeaderHeight = 178;
const double _kNutritionCardTop = 106;
const double _kNutritionCardHeight = 244;

/// Height of the compact nutrition card pinned at the top.
const double _kCompactNutritionCardHeight = 70;

/// How much closer the card may come back before it grows again; keeps it
/// from flickering at the top edge.
const double _kUnpinSlack = 4;
const double _kHomeSidePadding = 20;
const double _kHomeCardRadius = 30;

final NumberFormat _homeNumberFormat = NumberFormat.decimalPattern();

String _formatNumber(int value) => _homeNumberFormat.format(value);

/// The Home dashboard: green header, the scrollable content, the floating
/// navigation, and the nutrition card overlaid on top (owner request,
/// 2026-12-04). The green header and the nutrition card move up with the
/// page (the status bar stays green); once the card reaches the top of the
/// screen it shrinks into a compact card that stays there. Tapping the
/// compact card returns to the top.
class _HomeLayout extends StatefulWidget {
  const _HomeLayout({
    required this.dashboard,
    required this.userName,
    required this.selectedTab,
    required this.onScanMeal,
    required this.onTabSelected,
  });

  final HomeDashboard dashboard;
  final String? userName;
  final int selectedTab;
  final VoidCallback onScanMeal;
  final ValueChanged<int> onTabSelected;

  @override
  State<_HomeLayout> createState() => _HomeLayoutState();
}

class _HomeLayoutState extends State<_HomeLayout> {
  final _scroll = ScrollController();
  bool _pinned = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  /// How far the page scrolls before the card reaches the top of the screen.
  double get _travel =>
      AppResponsive.value(context, _kNutritionCardTop) -
      AppResponsive.value(context, AppShrinkingPinnedCard.topGap);

  double get _offset =>
      _scroll.hasClients ? _scroll.offset.clamp(0.0, double.infinity) : 0.0;

  void _onScroll() {
    final offset = _offset;
    final pinned = _pinned
        ? offset > _travel - AppResponsive.value(context, _kUnpinSlack)
        : offset >= _travel;
    if (pinned != _pinned) setState(() => _pinned = pinned);
  }

  void _scrollToTop() {
    if (!_scroll.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(0);
    } else {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = widget.dashboard.nutrition;
    return AppOverlayScaffold(
      // The header scrolls up with the page.
      header: AnimatedBuilder(
        animation: _scroll,
        // Fixed height behind the card: its text scales less than the page.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: _HomeHeader(
            dashboard: widget.dashboard,
            userName: widget.userName,
          ),
        ),
        builder: (context, child) =>
            Transform.translate(offset: Offset(0, -_offset), child: child),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: _HomeBody(
              dashboard: widget.dashboard,
              scrollController: _scroll,
              onScrollToTop: _scrollToTop,
              onScanMeal: widget.onScanMeal,
              selectedTab: widget.selectedTab,
              onTabSelected: widget.onTabSelected,
            ),
          ),
          // While pinned, the rest of the full card keeps scrolling with the
          // page, so no gap is left where it was.
          if (_pinned)
            Positioned(
              top: AppOverlayScaffold.contentTop(context, _kNutritionCardTop),
              left: AppResponsive.value(context, _kHomeSidePadding),
              right: AppResponsive.value(context, _kHomeSidePadding),
              child: ExcludeSemantics(
                child: AnimatedBuilder(
                  animation: _scroll,
                  child: _FloatingNutritionCard(
                    summary: summary,
                    onOpenDiary: () => context.goNamed('food-diary'),
                  ),
                  builder: (context, child) => Transform.translate(
                    offset: Offset(0, -_offset),
                    child: child,
                  ),
                ),
              ),
            ),
        ],
      ),
      foregrounds: [
        // The full card moves up with the page; while pinned, the shrunk
        // card at the top takes its place.
        Positioned(
          top: AppOverlayScaffold.contentTop(context, _kNutritionCardTop),
          left: AppResponsive.value(context, _kHomeSidePadding),
          right: AppResponsive.value(context, _kHomeSidePadding),
          child: Visibility(
            visible: !_pinned,
            maintainState: true,
            maintainAnimation: true,
            maintainSize: true,
            child: AnimatedBuilder(
              animation: _scroll,
              // Dragging the card scrolls the page too.
              child: AppScrollForwarder(
                controller: _scroll,
                child: _FloatingNutritionCard(
                  summary: summary,
                  // Its totals come from the Diary, so it opens it.
                  onOpenDiary: () => context.goNamed('food-diary'),
                ),
              ),
              builder: (context, child) => Transform.translate(
                offset: Offset(0, -_offset),
                child: child,
              ),
            ),
          ),
        ),
        // The status bar stays green while the header scrolls away.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: MediaQuery.paddingOf(context).top,
          child: const ColoredBox(color: AppColors.green),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: AppShrinkingPinnedCard(
            pinned: _pinned,
            fullHeight: AppResponsive.value(context, _kNutritionCardHeight),
            compactHeight: _kCompactNutritionCardHeight,
            full: _NutritionCard(summary: summary),
            compact: _CompactNutritionCard(
              summary: summary,
              onTap: _scrollToTop,
            ),
          ),
        ),
      ],
    );
  }
}

class _HomeBody extends StatelessWidget {
  const _HomeBody({
    required this.dashboard,
    required this.scrollController,
    required this.onScanMeal,
    required this.selectedTab,
    required this.onTabSelected,
    required this.onScrollToTop,
  });

  final ScrollController scrollController;

  /// Tapping Home while on Home returns to the top.
  final VoidCallback onScrollToTop;
  final VoidCallback onScanMeal;
  final HomeDashboard dashboard;
  final int selectedTab;
  final ValueChanged<int> onTabSelected;

  @override
  Widget build(BuildContext context) {
    final contentTop =
        MediaQuery.paddingOf(context).top +
        AppResponsive.value(
          context,
          _kNutritionCardTop + _kNutritionCardHeight,
        );
    final navigationBottom = AppFloatingNavigationBar.bottomOffset(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: _HomeContent(
            dashboard: dashboard,
            scrollController: scrollController,
            onScanMeal: onScanMeal,
            topPadding: contentTop,
            bottomPadding:
                navigationBottom + AppResponsive.value(context, 60 + 24),
          ),
        ),
        Positioned(
          left: AppResponsive.value(context, 10),
          right: AppResponsive.value(context, 10),
          bottom: navigationBottom,
          child: _HomeNavigation(
            selectedIndex: selectedTab,
            onSelected: onTabSelected,
            onReselected: onScrollToTop,
          ),
        ),
      ],
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.dashboard, required this.userName});

  final HomeDashboard dashboard;
  final String? userName;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final radius = Radius.circular(AppResponsive.value(context, 64));
    final name = userName?.trim().isNotEmpty == true
        ? displayName(userName!)
        : 'there';

    return Container(
      height: topInset + AppResponsive.value(context, _kHomeHeaderHeight),
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        AppResponsive.value(context, _kHomeSidePadding),
        topInset,
        AppResponsive.value(context, _kHomeSidePadding),
        0,
      ),
      decoration: BoxDecoration(
        color: AppColors.green,
        borderRadius: BorderRadius.only(
          bottomLeft: radius,
          bottomRight: radius,
        ),
      ),
      alignment: Alignment.topLeft,
      child: _headerContent(context, name),
    );
  }

  Widget _headerContent(BuildContext context, String name) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: AppResponsive.value(context, 40),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'NutriVision',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: AppResponsive.font(context, 15),
                  fontWeight: FontWeight.w700,
                ),
              ),
              _ProfileAvatarButton(onTap: () => context.go('/profile')),
            ],
          ),
        ),
        SizedBox(height: AppResponsive.value(context, 4)),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: dashboard.greetingLabel,
                  style: const TextStyle(fontWeight: FontWeight.w300),
                ),
                TextSpan(
                  text: '$name.',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ],
            ),
            maxLines: 1,
            style: TextStyle(
              color: Colors.white,
              fontSize: AppResponsive.font(context, 29),
              height: 1.13,
            ),
          ),
        ),
        SizedBox(height: AppResponsive.value(context, 6)),
        Text(
          dashboard.dayLabel,
          style: TextStyle(
            color: AppColors.softGreen,
            fontSize: AppResponsive.font(context, 12),
          ),
        ),
      ],
    );
  }
}

class _ProfileAvatarButton extends StatelessWidget {
  const _ProfileAvatarButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final size = AppResponsive.value(context, 40);
    return Semantics(
      button: true,
      label: 'Open profile',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        // The user's photo when they added one (owner request, 2026-12-04).
        child: AppAvatar(
          size: size,
          photo: _maybePhoto(context),
          borderColor: Colors.white,
          borderWidth: 2,
        ),
      ),
    );
  }
}

class _HomeContent extends StatelessWidget {
  const _HomeContent({
    required this.dashboard,
    required this.scrollController,
    required this.onScanMeal,
    required this.topPadding,
    required this.bottomPadding,
  });

  final HomeDashboard dashboard;
  final ScrollController scrollController;
  final VoidCallback onScanMeal;
  final double topPadding;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final recentMeal = dashboard.recentMeal;
    final suggestion = dashboard.suggestion;
    final smallGap = SizedBox(height: AppResponsive.value(context, 8));
    final sectionGap = SizedBox(height: AppResponsive.value(context, 12));

    return CustomScrollView(
      controller: scrollController,
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            AppResponsive.value(context, _kHomeSidePadding),
            topPadding + AppResponsive.value(context, 8),
            AppResponsive.value(context, _kHomeSidePadding),
            bottomPadding,
          ),
          sliver: SliverList(
            // Sections rise in one after another (owner request,
            // 2026-12-04).
            delegate: SliverChildListDelegate(
              AppEntrance.list([
                _ScanMealButton(onPressed: onScanMeal),
                smallGap,
                _ManualLogButton(
                  onPressed: () {
                    context.pushNamed('food-entry');
                  },
                ),
                sectionGap,
                const _WaterCard(),
                sectionGap,
                _SectionHeading(
                  title: 'Today’s diary',
                  action: 'Diary',
                  // The Diary is a section of the Meals tab.
                  onActionTap: () => context.goNamed('food-diary'),
                ),
                smallGap,
                if (recentMeal != null)
                  _RecentMealCard(
                    meal: recentMeal,
                    onTap: () {
                      context.read<MealsBloc>().add(
                        MealSelected(recentMeal.id),
                      );
                      context.pushNamed(
                        'meal-details',
                        queryParameters: {'id': recentMeal.id},
                      );
                    },
                  )
                else
                  _EmptyRecentMealCard(onTap: onScanMeal),
                if (suggestion != null) ...[
                  sectionGap,
                  _AiSuggestionCard(
                    suggestion: suggestion,
                    onTap: () {
                      if (suggestion.recipeId.isNotEmpty) {
                        context.read<RecommendationsBloc>().add(
                          RecipeDetailsRequested(suggestion.recipeId),
                        );
                      }
                      context.pushNamed(
                        'recipe-details',
                        queryParameters: suggestion.recipeId.isNotEmpty
                            ? {'id': suggestion.recipeId}
                            : const <String, String>{},
                      );
                    },
                    onAddToDiary: () => _logSuggestion(context, suggestion),
                    isSwapping: context.select(
                      (HomeBloc bloc) => bloc.state.isSwappingSuggestion,
                    ),
                    onSwap: () => context.read<HomeBloc>().add(
                      const HomeSuggestionSwapRequested(),
                    ),
                  ),
                ],
                if (!dashboard.hasLoggedMeals) ...[
                  sectionGap,
                  _GetStartedCard(onLogMeal: onScanMeal),
                ],
              ]),
            ),
          ),
        ),
      ],
    );
  }

  void _logSuggestion(BuildContext context, MealSuggestion suggestion) {
    final now = DateTime.now();
    // The tag Home chose ("For dinner"), else the next meal by order.
    final category =
        _slotFromTag(suggestion.tag) ??
        MealSlotResolver.nextSlot(context.read<MealsBloc>().state.meals, now);
    final meal = LoggedMeal(
      id: 'meal-${now.microsecondsSinceEpoch}',
      name: suggestion.title,
      category: category,
      timeLabel: 'Today',
      servingLabel: '1 serving · Added from a suggestion',
      imageUrl: suggestion.imageUrl,
      nutrition: MealNutrition.fromTotals(
        calories: suggestion.calories,
        proteinGrams: suggestion.proteinGrams,
        carbsGrams: suggestion.carbsGrams,
        fatGrams: suggestion.fatGrams,
      ),
      foods: [
        MealFoodItem(
          name: suggestion.title,
          amount: '1',
          unit: 'serving',
          caloriesPer100g: suggestion.calories.toDouble(),
          proteinPer100g: suggestion.proteinGrams.toDouble(),
          carbsPer100g: suggestion.carbsGrams.toDouble(),
          fatPer100g: suggestion.fatGrams.toDouble(),
          gramsPerServing: 100,
        ),
      ],
      loggedAt: now,
      recipeId: suggestion.recipeId.isEmpty ? null : suggestion.recipeId,
    );
    context.read<MealsBloc>().add(MealSaveRequested(meal));
    showMealSavedConfirmation(context, savedMeal: meal);
  }
}

/// The full nutrition card floating over the header. Tapping it opens the
/// Diary.
class _FloatingNutritionCard extends StatelessWidget {
  const _FloatingNutritionCard({
    required this.summary,
    required this.onOpenDiary,
  });

  final NutritionSummary summary;
  final VoidCallback onOpenDiary;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: AppResponsive.value(context, _kNutritionCardHeight),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surfaceGreen,
        borderRadius: BorderRadius.circular(
          AppResponsive.value(context, _kHomeCardRadius),
        ),
        boxShadow: AppShadows.floating,
      ),
      child: Semantics(
        button: true,
        hint: 'Opens the Diary',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onOpenDiary,
          child: _NutritionCard(summary: summary),
        ),
      ),
    );
  }
}

/// One-line nutrition summary pinned after scrolling down: a small calorie
/// ring, consumed and remaining calories, and the three macros. Tapping it
/// returns to the top, where the full card shows again.
class _CompactNutritionCard extends StatelessWidget {
  const _CompactNutritionCard({required this.summary, required this.onTap});

  final NutritionSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final over = summary.consumedCalories - summary.goalCalories;
    final balance = over > 0
        ? '${_formatNumber(over)} over goal'
        : '${_formatNumber(summary.remainingCalories)} remaining';
    final macros = [summary.protein, summary.carbs, summary.fat];
    final label =
        'Today’s nutrition: ${_formatNumber(summary.consumedCalories)} '
        'kilocalories consumed, $balance, goal '
        '${_formatNumber(summary.goalCalories)}. '
        '${macros.map((m) => '${m.label} ${m.consumed} of ${m.goal} grams').join(', ')}. '
        'Double tap to show the full card.';
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: v(14), vertical: v(10)),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: MediaQuery.sizeOf(context).width - v(2 * (20 + 14)),
                child: Row(
                  children: [
                    SizedBox.square(
                      dimension: v(40),
                      child: AppAnimatedProgress(
                        value: summary.caloriesProgress,
                        builder: (context, animated) =>
                            CircularProgressIndicator(
                              value: animated,
                              strokeWidth: v(5),
                              strokeCap: StrokeCap.round,
                              backgroundColor: AppColors.trackGreen,
                              color: AppProgressColors.of(
                                summary.consumedCalories,
                                summary.goalCalories,
                              ),
                            ),
                      ),
                    ),
                    SizedBox(width: v(10)),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_formatNumber(summary.consumedCalories)} kcal',
                            maxLines: 1,
                            style: TextStyle(
                              color: AppProgressColors.textOf(
                                summary.consumedCalories,
                                summary.goalCalories,
                              ),
                              fontSize: AppResponsive.font(context, 17),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            balance,
                            maxLines: 1,
                            style: TextStyle(
                              color: AppColors.mutedGreen,
                              fontSize: AppResponsive.font(context, 11),
                            ),
                          ),
                        ],
                      ),
                    ),
                    for (final macro in macros) ...[
                      SizedBox(width: v(8)),
                      _CompactMacro(macro: macro),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A macro in the compact card: initial, grams eaten, and a small bar
/// coloured by how close it is to the goal.
class _CompactMacro extends StatelessWidget {
  const _CompactMacro({required this.macro});

  final MacroSummary macro;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final progress = macro.goal > 0
        ? (macro.consumed / macro.goal).clamp(0.0, 1.0)
        : 0.0;
    return SizedBox(
      width: v(46),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${macro.label[0]} ${macro.consumed}g',
            maxLines: 1,
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 11),
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: v(4)),
          ClipRRect(
            borderRadius: BorderRadius.circular(v(4)),
            child: AppAnimatedProgress(
              value: progress,
              builder: (context, animated) => LinearProgressIndicator(
                value: animated,
                minHeight: 3,
                backgroundColor: AppColors.green.withValues(alpha: .13),
                color: AppProgressColors.of(macro.consumed, macro.goal),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NutritionCard extends StatelessWidget {
  const _NutritionCard({required this.summary});

  final NutritionSummary summary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(AppResponsive.value(context, 14)),
      decoration: BoxDecoration(
        color: AppColors.surfaceGreen,
        borderRadius: BorderRadius.circular(
          AppResponsive.value(context, _kHomeCardRadius),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkGreen.withValues(alpha: .06),
            blurRadius: 18,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Today’s nutrition',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 16),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 8)),
              Text(
                'From logged food',
                maxLines: 1,
                style: TextStyle(
                  color: AppColors.mutedGreen,
                  fontSize: AppResponsive.font(context, 12),
                ),
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 8)),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _CaloriesRing(
                    consumedCalories: summary.consumedCalories,
                    progress: summary.caloriesProgress,
                    color: AppProgressColors.of(
                      summary.consumedCalories,
                      summary.goalCalories,
                    ),
                    textColor: AppProgressColors.textOf(
                      summary.consumedCalories,
                      summary.goalCalories,
                    ),
                  ),
                  SizedBox(width: AppResponsive.value(context, 16)),
                  _CalorieBalance(summary: summary),
                ],
              ),
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 8)),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _MacroTile(
                  macro: summary.protein,
                  color: AppColors.softGreen,
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 8)),
              Expanded(
                child: _MacroTile(
                  macro: summary.carbs,
                  color: AppColors.yellow,
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 8)),
              Expanded(
                child: _MacroTile(macro: summary.fat, color: AppColors.peach),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CaloriesRing extends StatelessWidget {
  const _CaloriesRing({
    required this.consumedCalories,
    required this.progress,
    required this.color,
    required this.textColor,
  });

  final int consumedCalories;
  final double progress;

  /// The ring colour, by how close the day is to its calorie goal.
  final Color color;

  /// The number's colour: the ring's step in a shade readable as text.
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final size = AppResponsive.value(context, 118);
    return Semantics(
      label:
          '${_formatNumber(consumedCalories)} kilocalories consumed, '
          '${(progress * 100).round()} percent of goal',
      excludeSemantics: true,
      child: SizedBox(
        width: AppResponsive.value(context, 144),
        height: AppResponsive.value(context, 120),
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: size,
              height: size,
              child: AppAnimatedProgress(
                value: progress,
                builder: (context, animated) => CircularProgressIndicator(
                  value: animated,
                  strokeWidth: AppResponsive.value(context, 6),
                  strokeCap: StrokeCap.round,
                  backgroundColor: AppColors.trackGreen,
                  color: color,
                ),
              ),
            ),
            SizedBox(
              width: size * .78,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Counts to the new total when a meal is logged.
                    AppAnimatedCount(
                      value: consumedCalories,
                      builder: (context, shown) => Text(
                        _formatNumber(shown),
                        style: TextStyle(
                          color: textColor,
                          fontSize: AppResponsive.font(context, 32),
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                    ),
                    Text(
                      'kcal consumed',
                      style: TextStyle(
                        color: AppColors.mutedGreen,
                        fontSize: AppResponsive.font(context, 10),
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

class _CalorieBalance extends StatelessWidget {
  const _CalorieBalance({required this.summary});

  final NutritionSummary summary;

  @override
  Widget build(BuildContext context) {
    final over = summary.overCalories;
    final value = over > 0 ? over : summary.remainingCalories;
    final smallText = TextStyle(
      color: AppColors.mutedGreen,
      fontSize: AppResponsive.font(context, 12),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: _formatNumber(value),
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 28),
                  fontWeight: FontWeight.w800,
                ),
              ),
              TextSpan(
                text: ' kcal',
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 12),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          style: const TextStyle(color: AppColors.green),
        ),
        SizedBox(height: AppResponsive.value(context, 4)),
        Text(over > 0 ? 'over goal' : 'remaining', style: smallText),
        SizedBox(height: AppResponsive.value(context, 4)),
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'Goal '),
              TextSpan(
                text: '${_formatNumber(summary.goalCalories)} kcal',
                style: const TextStyle(
                  color: AppColors.darkGreen,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          style: smallText,
        ),
      ],
    );
  }
}

class _MacroTile extends StatelessWidget {
  const _MacroTile({required this.macro, required this.color});

  final MacroSummary macro;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final progress = macro.goal > 0
        ? (macro.consumed / macro.goal).clamp(0.0, 1.0)
        : 0.0;
    final textStyle = TextStyle(
      color: AppColors.darkGreen,
      fontSize: AppResponsive.font(context, 12),
    );

    return Semantics(
      label:
          '${macro.label} ${macro.consumed} of ${macro.goal} grams, '
          '${amountLeftLabel(macro.consumed, macro.goal)}',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.all(AppResponsive.value(context, 8)),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(AppResponsive.value(context, 16)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              macro.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textStyle,
            ),
            SizedBox(height: AppResponsive.value(context, 5)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                '${macro.consumed} / ${macro.goal} g',
                maxLines: 1,
                style: textStyle.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            SizedBox(height: AppResponsive.value(context, 5)),
            ClipRRect(
              borderRadius: BorderRadius.circular(100),
              child: AppAnimatedProgress(
                value: progress,
                builder: (context, animated) => LinearProgressIndicator(
                  value: animated,
                  minHeight: 3,
                  backgroundColor: AppColors.green.withValues(alpha: .13),
                  color: AppProgressColors.of(macro.consumed, macro.goal),
                ),
              ),
            ),
            SizedBox(height: AppResponsive.value(context, 4)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                amountLeftLabel(macro.consumed, macro.goal),
                maxLines: 1,
                style: textStyle.copyWith(
                  color: AppColors.mutedGreen,
                  fontSize: AppResponsive.font(context, 10.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScanMealButton extends StatelessWidget {
  const _ScanMealButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final circle = AppResponsive.value(context, 36);
    return AppPressable(
      child: Semantics(
        button: true,
        label: 'Scan a meal',
        excludeSemantics: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(100),
            child: Ink(
              height: AppResponsive.value(context, 52),
              padding: EdgeInsets.only(
                left: AppResponsive.value(context, 20),
                right: AppResponsive.value(context, 8),
              ),
              decoration: BoxDecoration(
                color: AppColors.green,
                borderRadius: BorderRadius.circular(100),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.center_focus_weak_rounded,
                    color: AppColors.lime,
                    size: AppResponsive.value(context, 20),
                  ),
                  SizedBox(width: AppResponsive.value(context, 10)),
                  Expanded(
                    child: Text(
                      'Scan a meal',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.lime,
                        fontSize: AppResponsive.font(context, 16),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Container(
                    width: circle,
                    height: circle,
                    decoration: const BoxDecoration(
                      color: AppColors.lime,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.north_east_rounded,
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

class _ManualLogButton extends StatelessWidget {
  const _ManualLogButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return AppPressable(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(100),
          child: Ink(
            height: AppResponsive.value(context, 36),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.borderGreen),
              borderRadius: BorderRadius.circular(100),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.add_rounded,
                  color: AppColors.green,
                  size: AppResponsive.value(context, 16),
                ),
                SizedBox(width: AppResponsive.value(context, 8)),
                Flexible(
                  child: Text(
                    'Log food manually',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.green,
                      fontSize: AppResponsive.font(context, 12),
                      fontWeight: FontWeight.w600,
                    ),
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

class _WaterCard extends StatelessWidget {
  const _WaterCard();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<WaterBloc, WaterState>(
      builder: (context, state) {
        final consumedMl = state.water.consumedMl;
        final goalMl = state.water.goalMl;
        final filledSegments = (state.water.progress * 8).round();
        // The same colours as calories (owner request, 2026-12-03).
        final barColor = AppProgressColors.of(consumedMl, goalMl);
        final labelColor = AppProgressColors.textOf(consumedMl, goalMl);
        final radius = BorderRadius.circular(
          AppResponsive.value(context, _kHomeCardRadius),
        );
        final buttonSize = AppResponsive.value(context, 54);

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => context.pushNamed('water-tracker'),
            borderRadius: radius,
            child: Ink(
              padding: EdgeInsets.symmetric(
                horizontal: AppResponsive.value(context, 16),
                vertical: AppResponsive.value(context, 11),
              ),
              decoration: BoxDecoration(
                color: AppColors.softGreen,
                borderRadius: radius,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      label:
                          'Water ${_formatNumber(consumedMl)} of '
                          '${_formatNumber(goalMl)} millilitres',
                      excludeSemantics: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.water_drop_outlined,
                                color: AppColors.green,
                                size: AppResponsive.value(context, 16),
                              ),
                              SizedBox(width: AppResponsive.value(context, 6)),
                              Text(
                                'Water',
                                style: TextStyle(
                                  color: AppColors.darkGreen,
                                  fontSize: AppResponsive.font(context, 14),
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              SizedBox(width: AppResponsive.value(context, 6)),
                              Flexible(
                                child: Text(
                                  '${_formatNumber(consumedMl)} / '
                                  '${_formatNumber(goalMl)} ml',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: labelColor,
                                    fontSize: AppResponsive.font(context, 12),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: AppResponsive.value(context, 6)),
                          Row(
                            children: [
                              for (var index = 0; index < 8; index++) ...[
                                if (index > 0)
                                  SizedBox(
                                    width: AppResponsive.value(context, 4),
                                  ),
                                Expanded(
                                  child: Container(
                                    height: AppResponsive.value(context, 5),
                                    decoration: BoxDecoration(
                                      color: index < filledSegments
                                          ? barColor
                                          : AppColors.trackGreen,
                                      borderRadius: BorderRadius.circular(100),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(width: AppResponsive.value(context, 12)),
                  Semantics(
                    button: true,
                    label: 'Add 250 millilitres of water',
                    excludeSemantics: true,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          context.read<WaterBloc>().add(const WaterAdded(250));
                          AppToast.show(
                            context,
                            message: 'Added 250 ml water',
                            type: AppToastType.success,
                          );
                        },
                        customBorder: const CircleBorder(),
                        child: Ink(
                          width: buttonSize,
                          height: buttonSize,
                          padding: EdgeInsets.all(
                            AppResponsive.value(context, 6),
                          ),
                          decoration: const BoxDecoration(
                            color: AppColors.green,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '+250 ml',
                                maxLines: 1,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: AppResponsive.font(context, 11),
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
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.action,
    required this.onActionTap,
  });

  final String title;
  final String action;
  final VoidCallback onActionTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 16),
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Semantics(
          button: true,
          label: 'Open $action',
          excludeSemantics: true,
          child: InkWell(
            onTap: onActionTap,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: AppResponsive.value(context, 6),
                vertical: AppResponsive.value(context, 8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    action,
                    style: TextStyle(
                      color: AppColors.green,
                      fontSize: AppResponsive.font(context, 12),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(width: AppResponsive.value(context, 4)),
                  Icon(
                    Icons.north_east_rounded,
                    color: AppColors.green,
                    size: AppResponsive.value(context, 14),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Meal or recipe photo with an icon fallback when no image is available.
class _HomeFoodImage extends StatelessWidget {
  const _HomeFoodImage({
    required this.imageUrl,
    required this.size,
    required this.fallbackIcon,
    required this.shape,
    this.fallbackColor = AppColors.green,
    this.fallbackBackground,
  });

  final String imageUrl;
  final double size;
  final IconData fallbackIcon;
  final ShapeBorder shape;
  final Color fallbackColor;
  final Color? fallbackBackground;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      color: fallbackBackground,
      alignment: Alignment.center,
      child: Icon(fallbackIcon, color: fallbackColor, size: size * .42),
    );
    Widget child = fallback;
    if (imageUrl.startsWith('http')) {
      child = AppNetworkImage(
        url: imageUrl,
        placeholder: Container(color: fallbackBackground),
        fallback: fallback,
      );
    } else if (imageUrl.startsWith('assets/')) {
      child = Image.asset(
        imageUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      );
    }
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: ClipPath(
          clipper: ShapeBorderClipper(shape: shape),
          child: SizedBox.expand(child: child),
        ),
      ),
    );
  }
}

class _MealCardShell extends StatelessWidget {
  const _MealCardShell({
    required this.onTap,
    required this.leading,
    required this.children,
    required this.semanticsLabel,
    this.color = AppColors.yellow,
  });

  final VoidCallback onTap;
  final Widget leading;
  final List<Widget> children;
  final String semanticsLabel;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(
      AppResponsive.value(context, _kHomeCardRadius),
    );
    final backing = AppResponsive.value(context, 72);
    return AppPressable(
      scale: .98,
      child: Semantics(
        button: true,
        label: semanticsLabel,
        excludeSemantics: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Ink(
              padding: EdgeInsets.all(AppResponsive.value(context, 8)),
              decoration: BoxDecoration(color: color, borderRadius: radius),
              child: Row(
                children: [
                  Container(
                    width: backing,
                    height: backing,
                    decoration: BoxDecoration(
                      color: AppColors.peach,
                      borderRadius: BorderRadius.circular(
                        AppResponsive.value(context, 22),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: leading,
                  ),
                  SizedBox(width: AppResponsive.value(context, 12)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: children,
                    ),
                  ),
                  SizedBox(width: AppResponsive.value(context, 8)),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.green,
                    size: AppResponsive.value(context, 18),
                  ),
                  SizedBox(width: AppResponsive.value(context, 8)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RecentMealCard extends StatelessWidget {
  const _RecentMealCard({required this.meal, required this.onTap});

  final RecentMeal meal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final photo = AppResponsive.value(context, 68);
    return _MealCardShell(
      onTap: onTap,
      semanticsLabel:
          '${meal.title}, ${meal.time}, estimated '
          '${_formatNumber(meal.calories)} kilocalories. Open meal details',
      leading: _HomeFoodImage(
        imageUrl: meal.imageUrl,
        size: photo,
        fallbackIcon: Icons.restaurant_rounded,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppResponsive.value(context, 20)),
        ),
      ),
      children: [
        Text(
          meal.time,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: AppColors.mutedGreen,
            fontSize: AppResponsive.font(context, 11),
          ),
        ),
        SizedBox(height: AppResponsive.value(context, 3)),
        Text(
          meal.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: AppColors.darkGreen,
            fontSize: AppResponsive.font(context, 14),
            fontWeight: FontWeight.w800,
            height: 1.2,
          ),
        ),
        SizedBox(height: AppResponsive.value(context, 3)),
        Text(
          'Est. ${_formatNumber(meal.calories)} kcal',
          style: TextStyle(
            color: AppColors.green,
            fontSize: AppResponsive.font(context, 12),
          ),
        ),
      ],
    );
  }
}

class _EmptyRecentMealCard extends StatelessWidget {
  const _EmptyRecentMealCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _MealCardShell(
      onTap: onTap,
      color: AppColors.yellow.withValues(alpha: .7),
      semanticsLabel: 'No meals logged yet today. Scan a meal',
      leading: Icon(
        Icons.add_a_photo_outlined,
        color: AppColors.green,
        size: AppResponsive.value(context, 26),
      ),
      children: [
        Text(
          'No meals logged yet today',
          style: TextStyle(
            color: AppColors.darkGreen,
            fontSize: AppResponsive.font(context, 14),
            fontWeight: FontWeight.w800,
            height: 1.2,
          ),
        ),
        SizedBox(height: AppResponsive.value(context, 3)),
        Text(
          'Scan a meal or log food manually to track calories & macros.',
          style: TextStyle(
            color: AppColors.mutedGreen,
            fontSize: AppResponsive.font(context, 11),
          ),
        ),
      ],
    );
  }
}

/// Shown to a user who has never logged a meal: three first steps, each one
/// tap away. It disappears by itself after the first logged meal.
class _GetStartedCard extends StatelessWidget {
  const _GetStartedCard({required this.onLogMeal});

  final VoidCallback onLogMeal;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Container(
      padding: EdgeInsets.fromLTRB(v(16), v(14), v(16), v(8)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(v(24)),
        border: Border.all(color: AppColors.borderGreen),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'New here? Start with these',
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 16),
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: v(4)),
          _GetStartedStep(
            number: 1,
            icon: Icons.restaurant_outlined,
            title: 'Log your first meal',
            subtitle: 'Take a photo, and we estimate the calories.',
            onTap: onLogMeal,
          ),
          _GetStartedStep(
            number: 2,
            icon: Icons.calendar_month_outlined,
            title: 'Plan your meals',
            subtitle: 'Get a day or week of meals that fit your goal.',
            onTap: () => context.go('/meal-plan'),
          ),
          _GetStartedStep(
            number: 3,
            icon: Icons.chat_bubble_outline,
            title: 'Ask the AI assistant',
            subtitle: 'Meal ideas and quick nutrition answers.',
            onTap: () => context.pushNamed('ai-chat'),
          ),
        ],
      ),
    );
  }
}

class _GetStartedStep extends StatelessWidget {
  const _GetStartedStep({
    required this.number,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final int number;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Semantics(
      button: true,
      label: 'Step $number: $title. $subtitle',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(v(16)),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: v(52)),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: v(8)),
            child: Row(
              children: [
                CircleAvatar(
                  radius: v(16),
                  backgroundColor: AppColors.lime.withValues(alpha: .55),
                  child: Icon(icon, size: v(18), color: AppColors.darkGreen),
                ),
                SizedBox(width: v(12)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: AppColors.darkGreen,
                          fontSize: AppResponsive.font(context, 14),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: AppColors.mutedGreen,
                          fontSize: AppResponsive.font(context, 12),
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.mutedGreen,
                  size: v(22),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Lines always reserved for the AI suggestion title, so one- and two-line
/// names keep the same layout. Longer names are shown in full and add lines.
const _kSuggestionTitleLines = 2;

class _AiSuggestionCard extends StatelessWidget {
  const _AiSuggestionCard({
    required this.suggestion,
    required this.onTap,
    required this.onAddToDiary,
    required this.onSwap,
    this.isSwapping = false,
  });

  final MealSuggestion suggestion;
  final VoidCallback onTap;
  final VoidCallback onAddToDiary;

  /// Replaces this suggestion with another suitable recipe.
  final VoidCallback onSwap;
  final bool isSwapping;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(
      AppResponsive.value(context, _kHomeCardRadius),
    );
    final photo = AppResponsive.value(context, 100);
    final gap = SizedBox(height: AppResponsive.value(context, 12));
    final titleStyle = TextStyle(
      color: Colors.white,
      fontSize: AppResponsive.font(context, 22),
      fontWeight: FontWeight.w800,
      height: 1.15,
    );
    // The title always gets at least two lines of space (at the current text
    // scale), so one- and two-line names keep the same card layout.
    final titleAreaHeight =
        (MediaQuery.textScalerOf(context).scale(titleStyle.fontSize!) *
                titleStyle.height! *
                _kSuggestionTitleLines)
            .ceilToDouble();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Ink(
          padding: EdgeInsets.all(AppResponsive.value(context, 20)),
          decoration: BoxDecoration(
            color: AppColors.green,
            borderRadius: radius,
          ),
          child: Stack(
            children: [
              Positioned(
                top: 0,
                right: 0,
                child: _HomeFoodImage(
                  imageUrl: suggestion.imageUrl,
                  size: photo,
                  fallbackIcon: Icons.restaurant_menu_rounded,
                  shape: const CircleBorder(),
                  fallbackColor: AppColors.lime,
                  fallbackBackground: AppColors.darkGreen,
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header + title are never shorter than the photo, so the
                  // description always starts below it at the same place.
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: photo),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: EdgeInsets.only(right: photo + 8),
                          child: Wrap(
                            spacing: AppResponsive.value(context, 8),
                            runSpacing: AppResponsive.value(context, 6),
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'Suggested for you',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: AppResponsive.font(context, 12),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: AppResponsive.value(context, 10),
                                  vertical: AppResponsive.value(context, 5),
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.lime,
                                  borderRadius: BorderRadius.circular(100),
                                ),
                                child: Text(
                                  suggestion.tag,
                                  style: TextStyle(
                                    color: AppColors.green,
                                    fontSize: AppResponsive.font(context, 11),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        gap,
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: titleAreaHeight,
                          ),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            // The title sits beside the photo, so it keeps
                            // the photo's width plus a gap clear (like the
                            // header row) and wraps instead of running under
                            // it.
                            child: Padding(
                              padding: EdgeInsets.only(right: photo + 8),
                              child: Text(suggestion.title, style: titleStyle),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  gap,
                  Text(
                    suggestion.description,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: AppResponsive.font(context, 13),
                      height: 1.5,
                    ),
                  ),
                  gap,
                  Text(
                    'Est. ${_formatNumber(suggestion.calories)} kcal · '
                    '${suggestion.proteinGrams} g protein\n'
                    '${suggestion.carbsGrams} g carbs · '
                    '${suggestion.fatGrams} g fat',
                    style: TextStyle(
                      color: AppColors.softGreen,
                      fontSize: AppResponsive.font(context, 12),
                      height: 1.35,
                    ),
                  ),
                  gap,
                  // Figma: refresh circle on the left, "Add to diary" right.
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _SwapSuggestionButton(
                        mealTitle: suggestion.title,
                        busy: isSwapping,
                        onPressed: isSwapping ? null : onSwap,
                      ),
                      SizedBox(width: AppResponsive.value(context, 8)),
                      Flexible(
                        child: _AddToDiaryButton(onPressed: onAddToDiary),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lime 36 refresh circle on the green suggestion card (Figma "Actions").
class _SwapSuggestionButton extends StatelessWidget {
  const _SwapSuggestionButton({
    required this.mealTitle,
    required this.busy,
    required this.onPressed,
  });

  final String mealTitle;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final size = AppResponsive.value(context, 36);
    final iconSize = AppResponsive.value(context, 20);
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: busy
          ? 'Finding another suggestion'
          : 'Swap $mealTitle for another suggestion',
      onTap: onPressed,
      excludeSemantics: true,
      child: Tooltip(
        message: 'Swap suggestion',
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            key: const ValueKey('homeSuggestionSwap'),
            onTap: onPressed,
            customBorder: const CircleBorder(),
            child: Ink(
              width: size,
              height: size,
              decoration: const BoxDecoration(
                color: AppColors.lime,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: busy
                    ? SizedBox(
                        width: iconSize * .8,
                        height: iconSize * .8,
                        child: const CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.green,
                        ),
                      )
                    : Icon(
                        Icons.sync_rounded,
                        color: AppColors.green,
                        size: iconSize,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AddToDiaryButton extends StatelessWidget {
  const _AddToDiaryButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final circle = AppResponsive.value(context, 20);
    return Semantics(
      button: true,
      label: 'Add to diary',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(100),
          child: Ink(
            height: AppResponsive.value(context, 36),
            padding: EdgeInsets.only(
              left: AppResponsive.value(context, 18),
              right: AppResponsive.value(context, 8),
            ),
            decoration: BoxDecoration(
              color: AppColors.lime,
              borderRadius: BorderRadius.circular(100),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Add to diary',
                  style: TextStyle(
                    color: AppColors.green,
                    fontSize: AppResponsive.font(context, 12),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(width: AppResponsive.value(context, 6)),
                Container(
                  width: circle,
                  height: circle,
                  decoration: const BoxDecoration(
                    color: AppColors.green,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    color: AppColors.lime,
                    size: AppResponsive.value(context, 14),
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

class _HomeNavigation extends StatelessWidget {
  const _HomeNavigation({
    required this.selectedIndex,
    required this.onSelected,
    this.onReselected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback? onReselected;

  @override
  Widget build(BuildContext context) {
    return AppFloatingNavigationBar(
      selectedIndex: selectedIndex,
      onSelected: onSelected,
      onReselected: onReselected,
    );
  }
}

/// The profile photo, when the profile bloc is in the tree (not in some
/// isolated widget tests).
Uint8List? _maybePhoto(BuildContext context) {
  try {
    return context.select((ProfileIdentityBloc b) => b.state.photo);
  } catch (_) {
    return null;
  }
}

/// The meal slot a suggestion tag names ("For dinner" → Dinner), or null.
String? _slotFromTag(String tag) {
  final lower = tag.toLowerCase();
  if (lower.contains('breakfast')) return 'Breakfast';
  if (lower.contains('lunch')) return 'Lunch';
  if (lower.contains('dinner')) return 'Dinner';
  if (lower.contains('snack')) return 'Snack';
  return null;
}
