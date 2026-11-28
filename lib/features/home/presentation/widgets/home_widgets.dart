part of '../screens/home_screen.dart';

class _HomeBody extends StatelessWidget {
  const _HomeBody({
    required this.dashboard,
    required this.onScanMeal,
    required this.selectedTab,
    required this.onTabSelected,
  });

  final VoidCallback onScanMeal;
  final HomeDashboard dashboard;
  final int selectedTab;
  final ValueChanged<int> onTabSelected;

  @override
  Widget build(BuildContext context) {
    final headerHeight = AppOverlayScaffold.contentTop(
      context,
      AppResponsive.standardHeaderHeight,
    );
    final nutritionHeight = AppResponsive.value(context, 212);
    final overlap = AppResponsive.value(context, 40);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: _HomeContent(
            dashboard: dashboard,
            onScanMeal: onScanMeal,
            topPadding: headerHeight + nutritionHeight - overlap,
          ),
        ),
        Positioned(
          left: AppResponsive.value(context, 14),
          right: AppResponsive.value(context, 14),
          bottom: AppFloatingNavigationBar.bottomOffset(context),
          child: _HomeNavigation(
            selectedIndex: selectedTab,
            onSelected: onTabSelected,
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
    return Container(
      height:
          MediaQuery.paddingOf(context).top +
          AppResponsive.value(context, AppResponsive.standardHeaderHeight),
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        AppResponsive.value(context, 22),
        topInset + AppResponsive.value(context, 14),
        AppResponsive.value(context, 22),
        AppResponsive.value(context, 24),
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
              Text(
                'NutriVision',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: AppResponsive.font(context, 14),
                  fontWeight: FontWeight.w800,
                ),
              ),
              InkWell(
                onTap: () => context.go('/profile'),
                customBorder: const CircleBorder(),
                child: Container(
                  width: AppResponsive.value(context, 40),
                  height: AppResponsive.value(context, 40),
                  decoration: BoxDecoration(
                    color: AppColors.peach,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: Icon(
                    Icons.person,
                    color: AppColors.green,
                    size: AppResponsive.value(context, 22),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 8)),
          Center(
            child: Column(
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: RichText(
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    text: TextSpan(
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: AppResponsive.font(context, 28),
                        fontWeight: FontWeight.w300,
                        height: 1.1,
                      ),
                      children: [
                        TextSpan(text: dashboard.greetingLabel),
                        TextSpan(
                          text: userName?.trim().isNotEmpty == true
                              ? userName!.trim()
                              : 'there',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: AppResponsive.value(context, 3)),
                Text(
                  dashboard.dayLabel,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.softGreen,
                    fontSize: AppResponsive.font(context, 11),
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

class _HomeContent extends StatelessWidget {
  const _HomeContent({
    required this.dashboard,
    required this.onScanMeal,
    required this.topPadding,
  });

  final HomeDashboard dashboard;
  final VoidCallback onScanMeal;
  final double topPadding;

  @override
  Widget build(BuildContext context) {
    final recentMeal = dashboard.recentMeal;
    final suggestion = dashboard.suggestion;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            AppResponsive.value(context, 20),
            topPadding + AppResponsive.value(context, 16),
            AppResponsive.value(context, 20),
            AppResponsive.value(context, 118),
          ),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              _ScanMealButton(onPressed: onScanMeal),
              SizedBox(height: AppResponsive.value(context, 9)),
              _ManualLogButton(
                onPressed: () {
                  context.pushNamed(
                    'food-entry',
                    queryParameters: {'mode': 'log'},
                  );
                },
              ),
              SizedBox(height: AppResponsive.value(context, 12)),
              const _WaterCard(),
              SizedBox(height: AppResponsive.value(context, 16)),
              _SectionHeading(
                title: 'Recently logged',
                action: 'Diary',
                onActionTap: () => context.pushNamed('food-diary'),
              ),
              SizedBox(height: AppResponsive.value(context, 8)),
              if (recentMeal != null)
                _RecentMealCard(
                  meal: recentMeal,
                  onTap: () {
                    context.read<MealsBloc>().add(MealSelected(recentMeal.id));
                    context.pushNamed(
                      'meal-details',
                      queryParameters: {'id': recentMeal.id},
                    );
                  },
                )
              else
                _EmptyRecentMealCard(onTap: onScanMeal),
              if (suggestion != null) ...[
                SizedBox(height: AppResponsive.value(context, 14)),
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
                ),
              ],
            ]),
          ),
        ),
      ],
    );
  }

  void _logSuggestion(BuildContext context, MealSuggestion suggestion) {
    final now = DateTime.now();
    final category = MealDraft.inferCategoryForTime(now);
    final meal = LoggedMeal(
      id: 'meal-${now.microsecondsSinceEpoch}',
      name: suggestion.title,
      category: category,
      timeLabel: 'Today',
      servingLabel: '1 serving · Added from AI suggestion',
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

class _NutritionCard extends StatelessWidget {
  const _NutritionCard({required this.summary});

  final NutritionSummary summary;

  @override
  Widget build(BuildContext context) {
    final over = summary.overCalories;
    return Container(
      padding: EdgeInsets.all(AppResponsive.value(context, 16)),
      decoration: BoxDecoration(
        color: AppColors.softGreen,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Today’s nutrition',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 14),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'From logged food',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.mutedGreen,
                    fontSize: AppResponsive.font(context, 10),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 11)),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _CaloriesRing(
                      consumedCalories: summary.consumedCalories,
                      progress: summary.caloriesProgress,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Flexible(
                        child: _NutritionNumber(
                          value: over > 0
                              ? '$over'
                              : '${summary.remainingCalories}',
                          unit: 'kcal',
                          label: over > 0 ? 'over goal' : 'remaining',
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: _NutritionNumber(
                          value: '${summary.goalCalories}',
                          unit: 'kcal',
                          label: 'Goal',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 10)),
          Row(
            children: [
              Expanded(
                child: _MacroPill(
                  label: summary.protein.label,
                  value:
                      '${summary.protein.consumed} / ${summary.protein.goal} g',
                  color: AppColors.cream,
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: _MacroPill(
                  label: summary.carbs.label,
                  value: '${summary.carbs.consumed} / ${summary.carbs.goal} g',
                  color: AppColors.yellow,
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: _MacroPill(
                  label: summary.fat.label,
                  value: '${summary.fat.consumed} / ${summary.fat.goal} g',
                  color: AppColors.peach,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CaloriesRing extends StatelessWidget {
  const _CaloriesRing({required this.consumedCalories, required this.progress});

  final int consumedCalories;
  final double progress;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppResponsive.value(context, 90),
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: AppResponsive.value(context, 90),
            height: AppResponsive.value(context, 90),
            child: CircularProgressIndicator(
              value: progress,
              strokeWidth: AppResponsive.value(context, 4.5),
              backgroundColor: AppColors.borderGreen.withValues(alpha: .35),
              color: AppColors.green,
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                consumedCalories.toStringAsFixed(0),
                style: TextStyle(
                  color: AppColors.green,
                  fontSize: AppResponsive.font(context, 22),
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                'kcal consumed',
                style: TextStyle(
                  color: AppColors.mutedGreen,
                  fontSize: AppResponsive.font(context, 9),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NutritionNumber extends StatelessWidget {
  const _NutritionNumber({
    required this.value,
    required this.unit,
    required this.label,
  });

  final String value;
  final String unit;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                style: TextStyle(
                  color: AppColors.green,
                  fontSize: AppResponsive.font(context, 22),
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 3)),
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  unit,
                  style: TextStyle(
                    color: AppColors.mutedGreen,
                    fontSize: AppResponsive.font(context, 10),
                  ),
                ),
              ),
            ],
          ),
        ),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: AppColors.mutedGreen,
            fontSize: AppResponsive.font(context, 10),
          ),
        ),
      ],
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
        horizontal: AppResponsive.value(context, 8),
        vertical: AppResponsive.value(context, 7),
      ),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 10),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 10),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanMealButton extends StatelessWidget {
  const _ScanMealButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => _FilledPillButton(
    label: 'Scan a meal',
    icon: Icons.center_focus_weak_rounded,
    onPressed: onPressed,
  );
}

class _FilledPillButton extends StatelessWidget {
  const _FilledPillButton({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(100),
        child: Ink(
          height: AppResponsive.value(context, 50),
          padding: EdgeInsets.symmetric(
            horizontal: AppResponsive.value(context, 12),
          ),
          decoration: BoxDecoration(
            color: AppColors.green,
            borderRadius: BorderRadius.circular(100),
          ),
          child: Row(
            children: [
              Icon(icon, color: AppColors.lime, size: 18),
              SizedBox(width: AppResponsive.value(context, 7)),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: AppColors.lime,
                    fontSize: AppResponsive.font(context, 13),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const Icon(Icons.arrow_forward_rounded, color: AppColors.lime),
            ],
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
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(100),
        child: Ink(
          height: AppResponsive.value(context, 40),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.borderGreen),
            borderRadius: BorderRadius.circular(100),
          ),
          child: Center(
            child: Text(
              '+  Log food manually',
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 11),
                fontWeight: FontWeight.w600,
              ),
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

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => context.pushNamed('water-tracker'),
            borderRadius: BorderRadius.circular(
              AppResponsive.value(context, 21),
            ),
            child: Ink(
              padding: EdgeInsets.symmetric(
                horizontal: AppResponsive.value(context, 12),
                vertical: AppResponsive.value(context, 13),
              ),
              decoration: BoxDecoration(
                color: AppColors.softGreen,
                borderRadius: BorderRadius.circular(
                  AppResponsive.value(context, 21),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.water_drop_outlined,
                    color: AppColors.green,
                    size: 22,
                  ),
                  SizedBox(width: AppResponsive.value(context, 5)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RichText(
                          text: TextSpan(
                            style: TextStyle(
                              color: AppColors.darkGreen,
                              fontSize: AppResponsive.font(context, 9),
                            ),
                            children: [
                              const TextSpan(
                                text: 'Water ',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              TextSpan(text: '$consumedMl / $goalMl ml'),
                            ],
                          ),
                        ),
                        SizedBox(height: AppResponsive.value(context, 5)),
                        Row(
                          children: List.generate(
                            8,
                            (index) => Expanded(
                              child: Container(
                                height: 6,
                                margin: EdgeInsets.only(
                                  right: index == 7
                                      ? 0
                                      : AppResponsive.value(context, 3),
                                ),
                                decoration: BoxDecoration(
                                  color: index < filledSegments
                                      ? AppColors.green
                                      : AppColors.borderGreen,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: AppResponsive.value(context, 8)),
                  Material(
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
                      borderRadius: BorderRadius.circular(100),
                      child: Ink(
                        width: AppResponsive.value(context, 44),
                        height: AppResponsive.value(context, 44),
                        decoration: const BoxDecoration(
                          color: AppColors.green,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            '+250 ml',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: AppResponsive.font(context, 10),
                              fontWeight: FontWeight.w800,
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
        Text(
          title,
          style: TextStyle(
            color: AppColors.darkGreen,
            fontSize: AppResponsive.font(context, 14),
            fontWeight: FontWeight.w800,
          ),
        ),
        InkWell(
          onTap: onActionTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  action,
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 10),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(width: AppResponsive.value(context, 2)),
                Icon(
                  Icons.open_in_new_rounded,
                  color: AppColors.darkGreen,
                  size: AppResponsive.value(context, 10),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _RecentMealCard extends StatelessWidget {
  const _RecentMealCard({required this.meal, required this.onTap});

  final RecentMeal meal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(
      AppResponsive.value(context, 21),
    );
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: borderRadius,
        child: Ink(
          padding: EdgeInsets.all(AppResponsive.value(context, 15)),
          decoration: BoxDecoration(
            color: AppColors.yellow,
            borderRadius: borderRadius,
          ),
          child: Row(
            children: [
              Container(
                width: AppResponsive.value(context, 66),
                height: AppResponsive.value(context, 66),
                decoration: BoxDecoration(
                  color: AppColors.peach,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.restaurant, color: AppColors.green),
              ),
              SizedBox(width: AppResponsive.value(context, 9)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      meal.time,
                      style: TextStyle(
                        color: AppColors.mutedGreen,
                        fontSize: AppResponsive.font(context, 10),
                      ),
                    ),
                    Text(
                      meal.title,
                      style: TextStyle(
                        color: AppColors.darkGreen,
                        fontSize: AppResponsive.font(context, 14),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Est. ${meal.calories} kcal',
                      style: TextStyle(
                        color: AppColors.mutedGreen,
                        fontSize: AppResponsive.font(context, 10),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.green),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyRecentMealCard extends StatelessWidget {
  const _EmptyRecentMealCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(
      AppResponsive.value(context, 21),
    );
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: borderRadius,
        child: Ink(
          padding: EdgeInsets.all(AppResponsive.value(context, 15)),
          decoration: BoxDecoration(
            color: AppColors.yellow.withValues(alpha: 0.7),
            borderRadius: borderRadius,
          ),
          child: Row(
            children: [
              Container(
                width: AppResponsive.value(context, 54),
                height: AppResponsive.value(context, 54),
                decoration: BoxDecoration(
                  color: AppColors.peach,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.add_a_photo_outlined,
                  color: AppColors.green,
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 10)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'No meals logged yet today',
                      style: TextStyle(
                        color: AppColors.darkGreen,
                        fontSize: AppResponsive.font(context, 13),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: AppResponsive.value(context, 2)),
                    Text(
                      'Scan a meal or log food manually to track calories & macros.',
                      style: TextStyle(
                        color: AppColors.mutedGreen,
                        fontSize: AppResponsive.font(context, 10.5),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.green),
            ],
          ),
        ),
      ),
    );
  }
}

class _AiSuggestionCard extends StatelessWidget {
  const _AiSuggestionCard({
    required this.suggestion,
    required this.onTap,
    required this.onAddToDiary,
  });

  final MealSuggestion suggestion;
  final VoidCallback onTap;
  final VoidCallback onAddToDiary;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(
      AppResponsive.value(context, 24),
    );
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: borderRadius,
        child: Ink(
          padding: EdgeInsets.all(AppResponsive.value(context, 20)),
          decoration: BoxDecoration(
            color: AppColors.green,
            borderRadius: borderRadius,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'AI suggestion',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: AppResponsive.font(context, 11),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.lime,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      suggestion.tag,
                      style: TextStyle(
                        color: AppColors.green,
                        fontSize: AppResponsive.font(context, 7),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: AppResponsive.value(context, 9)),
              Text(
                suggestion.title.replaceFirst(' & ', ' &\n'),
                style: TextStyle(
                  color: Colors.white,
                  fontSize: AppResponsive.font(context, 22),
                  fontWeight: FontWeight.w800,
                  height: 1.05,
                ),
              ),
              SizedBox(height: AppResponsive.value(context, 9)),
              Text(
                suggestion.description,
                style: TextStyle(
                  color: AppColors.softGreen,
                  fontSize: AppResponsive.font(context, 10),
                  height: 1.35,
                ),
              ),
              SizedBox(height: AppResponsive.value(context, 9)),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Est. ${suggestion.calories} kcal · ${suggestion.proteinGrams} g protein\n${suggestion.carbsGrams} g carbs · ${suggestion.fatGrams} g fat',
                      style: TextStyle(
                        color: AppColors.softGreen,
                        fontSize: AppResponsive.font(context, 10),
                        height: 1.35,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: onAddToDiary,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.lime,
                      foregroundColor: AppColors.green,
                      padding: EdgeInsets.symmetric(
                        horizontal: AppResponsive.value(context, 10),
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: const StadiumBorder(),
                    ),
                    child: const Text(
                      'Add to diary ✓',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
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

class _HomeNavigation extends StatelessWidget {
  const _HomeNavigation({
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return AppFloatingNavigationBar(
      selectedIndex: selectedIndex,
      onSelected: onSelected,
    );
  }
}
