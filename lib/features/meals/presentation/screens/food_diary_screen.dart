import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../home/presentation/bloc/home_bloc.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';
import '../../../recommendations/presentation/bloc/recommendations_bloc.dart';
import '../../domain/entities/logged_meal.dart';
import '../bloc/meals_bloc.dart';

/// Daily grouped food log screen matching Figma `NutriVision · Food Diary` (`185:3865`).
class FoodDiaryScreen extends StatefulWidget {
  const FoodDiaryScreen({super.key, this.initialDateIso});

  final String? initialDateIso;

  @override
  State<FoodDiaryScreen> createState() => _FoodDiaryScreenState();
}

class _FoodDiaryScreenState extends State<FoodDiaryScreen> {
  static const _groups = [
    (category: 'Breakfast', title: 'Breakfast', icon: Icons.wb_sunny_outlined),
    (category: 'Lunch', title: 'Lunch', icon: Icons.lunch_dining_outlined),
    (category: 'Dinner', title: 'Dinner', icon: Icons.dinner_dining_outlined),
    (category: 'Snack', title: 'Snacks', icon: Icons.cookie_outlined),
  ];

  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    final parsed = widget.initialDateIso != null
        ? DateTime.tryParse(widget.initialDateIso!)
        : null;
    final base = parsed ?? DateTime.now();
    _selectedDate = DateTime(base.year, base.month, base.day);
  }

  bool get _isToday {
    final now = DateTime.now();
    return _selectedDate.year == now.year &&
        _selectedDate.month == now.month &&
        _selectedDate.day == now.day;
  }

  String get _selectedDateIso =>
      '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final headerHeight = AppOverlayScaffold.contentTop(
      context,
      AppResponsive.standardHeaderHeight,
    );

    var goalCal = 2000;
    var goalP = 120;
    var goalC = 220;
    var goalF = 65;
    try {
      final targets = BlocProvider.of<OnboardingBloc>(
        context,
        listen: true,
      ).state.targets;
      goalCal = targets.calories;
      goalP = targets.proteinGrams;
      goalC = targets.carbsGrams;
      goalF = targets.fatGrams;
    } catch (_) {}

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: AppOverlayScaffold(
        header: Container(
          width: double.infinity,
          constraints: BoxConstraints(
            minHeight:
                topInset +
                AppResponsive.value(
                  context,
                  AppResponsive.standardHeaderHeight,
                ),
          ),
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
                  InkWell(
                    onTap: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/home');
                      }
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Home',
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
                  FilledButton.icon(
                    onPressed: () => context.pushNamed('meal-scan'),
                    icon: const Icon(Icons.center_focus_weak_rounded, size: 15),
                    label: const Text(
                      'Scan meal',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.lime,
                      foregroundColor: AppColors.darkGreen,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: const StadiumBorder(),
                    ),
                  ),
                ],
              ),
              SizedBox(height: AppResponsive.value(context, 10)),
              Text(
                'Food diary',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: AppResponsive.font(context, 26),
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: AppResponsive.value(context, 4)),
              Text(
                'Every logged meal across your day.',
                style: TextStyle(
                  color: AppColors.softGreen,
                  fontSize: AppResponsive.font(context, 13),
                ),
              ),
            ],
          ),
        ),
        body: BlocBuilder<MealsBloc, MealsState>(
          builder: (context, mealsState) {
            final dayMeals = mealsState.meals
                .where((m) => m.dateKey == _selectedDateIso)
                .toList(growable: false);
            var consumedCal = 0;
            var consumedP = 0;
            var consumedC = 0;
            var consumedF = 0;
            for (final meal in dayMeals) {
              if (!meal.isEaten) continue;
              consumedCal += meal.nutrition.calories;
              consumedP += meal.nutrition.proteinGrams;
              consumedC += meal.nutrition.carbsGrams;
              consumedF += meal.nutrition.fatGrams;
            }
            final remainingCal = goalCal > consumedCal
                ? goalCal - consumedCal
                : 0;

            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                AppResponsive.value(context, 20),
                headerHeight + AppResponsive.value(context, 14),
                AppResponsive.value(context, 20),
                AppResponsive.value(context, 36),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Date navigation row
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppResponsive.value(context, 8),
                      vertical: AppResponsive.value(context, 6),
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.softGreen),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          onPressed: () {
                            setState(() {
                              _selectedDate = _selectedDate.subtract(
                                const Duration(days: 1),
                              );
                            });
                          },
                          icon: const Icon(
                            Icons.chevron_left_rounded,
                            color: AppColors.darkGreen,
                          ),
                        ),
                        Column(
                          children: [
                            Text(
                              DateFormat('EEEE, MMM d').format(_selectedDate),
                              style: TextStyle(
                                color: AppColors.darkGreen,
                                fontSize: AppResponsive.font(context, 14.5),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (_isToday)
                              Text(
                                'Today',
                                style: TextStyle(
                                  color: AppColors.green,
                                  fontSize: AppResponsive.font(context, 11),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                        IconButton(
                          onPressed: () {
                            setState(() {
                              _selectedDate = _selectedDate.add(
                                const Duration(days: 1),
                              );
                            });
                          },
                          icon: const Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.darkGreen,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: AppResponsive.value(context, 14)),
                  // Daily intake summary card
                  Container(
                    padding: EdgeInsets.all(AppResponsive.value(context, 16)),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.softGreen),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Daily intake',
                              style: TextStyle(
                                color: AppColors.darkGreen,
                                fontSize: AppResponsive.font(context, 16),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '${dayMeals.length} ${dayMeals.length == 1 ? 'entry' : 'entries'}',
                              style: TextStyle(
                                color: AppColors.mutedGreen,
                                fontSize: AppResponsive.font(context, 11.5),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: AppResponsive.value(context, 12)),
                        Row(
                          children: [
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: AppResponsive.value(context, 16),
                                vertical: AppResponsive.value(context, 14),
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.softGreen,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    '$consumedCal',
                                    style: TextStyle(
                                      color: AppColors.green,
                                      fontSize: AppResponsive.font(context, 24),
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    'kcal eaten',
                                    style: TextStyle(
                                      color: AppColors.mutedGreen,
                                      fontSize: AppResponsive.font(
                                        context,
                                        10.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(width: AppResponsive.value(context, 16)),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '$remainingCal kcal left',
                                    style: TextStyle(
                                      color: AppColors.darkGreen,
                                      fontSize: AppResponsive.font(context, 20),
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  SizedBox(
                                    height: AppResponsive.value(context, 3),
                                  ),
                                  Text(
                                    'Daily target: $goalCal kcal',
                                    style: TextStyle(
                                      color: AppColors.mutedGreen,
                                      fontSize: AppResponsive.font(context, 12),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: AppResponsive.value(context, 14)),
                        Row(
                          children: [
                            Expanded(
                              child: _DiaryMacroTile(
                                label: 'Protein',
                                consumed: consumedP,
                                goal: goalP,
                                color: AppColors.cream,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _DiaryMacroTile(
                                label: 'Carbs',
                                consumed: consumedC,
                                goal: goalC,
                                color: AppColors.yellow,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _DiaryMacroTile(
                                label: 'Fat',
                                consumed: consumedF,
                                goal: goalF,
                                color: AppColors.peach,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: AppResponsive.value(context, 18)),
                  // Meal occasion groups
                  ..._groups.map((g) {
                    final groupMeals = dayMeals
                        .where(
                          (m) =>
                              m.category.toLowerCase() ==
                              g.category.toLowerCase(),
                        )
                        .toList(growable: false);
                    return _buildOccasionSection(
                      context,
                      category: g.category,
                      title: g.title,
                      icon: g.icon,
                      meals: groupMeals,
                    );
                  }),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildOccasionSection(
    BuildContext context, {
    required String category,
    required String title,
    required IconData icon,
    required List<LoggedMeal> meals,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: AppResponsive.value(context, 18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(icon, size: 19, color: AppColors.green),
                  const SizedBox(width: 6),
                  Text(
                    title,
                    style: TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: AppResponsive.font(context, 17),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: () {
                  context.pushNamed(
                    'food-entry',
                    queryParameters: {
                      'mode': 'log',
                      'category': category,
                      'date': _selectedDateIso,
                    },
                  );
                },
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text(
                  'Add food',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                style: TextButton.styleFrom(foregroundColor: AppColors.green),
              ),
            ],
          ),
          if (meals.isEmpty) ...[
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(AppResponsive.value(context, 14)),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.softGreen),
              ),
              child: Text(
                'Nothing logged for $title yet.',
                style: TextStyle(
                  color: AppColors.mutedGreen,
                  fontSize: AppResponsive.font(context, 12.5),
                ),
              ),
            ),
            if (category == 'Dinner' && _isToday)
              _buildDinnerSuggestion(context),
          ] else
            ...meals.map(
              (meal) => Padding(
                padding: EdgeInsets.only(top: AppResponsive.value(context, 8)),
                child: InkWell(
                  onTap: () {
                    context.read<MealsBloc>().add(MealSelected(meal.id));
                    context.pushNamed(
                      'meal-details',
                      queryParameters: {'id': meal.id},
                    );
                  },
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: EdgeInsets.all(AppResponsive.value(context, 14)),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.softGreen),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: AppResponsive.value(context, 48),
                          height: AppResponsive.value(context, 48),
                          decoration: BoxDecoration(
                            color: AppColors.yellow,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.restaurant_rounded,
                            color: AppColors.green,
                          ),
                        ),
                        SizedBox(width: AppResponsive.value(context, 12)),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                meal.name,
                                style: TextStyle(
                                  color: AppColors.darkGreen,
                                  fontSize: AppResponsive.font(context, 14.5),
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              SizedBox(height: AppResponsive.value(context, 2)),
                              Text(
                                '${meal.timeLabel} · ${meal.nutrition.protein} P · ${meal.nutrition.carbs} C · ${meal.nutrition.fat} F',
                                style: TextStyle(
                                  color: AppColors.mutedGreen,
                                  fontSize: AppResponsive.font(context, 11.5),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${meal.nutrition.calories} kcal',
                          style: TextStyle(
                            color: AppColors.darkGreen,
                            fontSize: AppResponsive.font(context, 13.5),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDinnerSuggestion(BuildContext context) {
    try {
      final suggestion = BlocProvider.of<HomeBloc>(
        context,
        listen: true,
      ).state.dashboard?.suggestion;
      if (suggestion == null) return const SizedBox.shrink();

      return Padding(
        padding: EdgeInsets.only(top: AppResponsive.value(context, 10)),
        child: InkWell(
          onTap: () {
            if (suggestion.recipeId.isNotEmpty) {
              try {
                context.read<RecommendationsBloc>().add(
                  RecipeDetailsRequested(suggestion.recipeId),
                );
              } catch (_) {}
            }
            context.pushNamed(
              'recipe-details',
              queryParameters: suggestion.recipeId.isNotEmpty
                  ? {'id': suggestion.recipeId}
                  : const <String, String>{},
            );
          },
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: EdgeInsets.all(AppResponsive.value(context, 16)),
            decoration: BoxDecoration(
              color: AppColors.green,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'AI DINNER SUGGESTION',
                        style: TextStyle(
                          color: AppColors.lime,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        suggestion.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${suggestion.calories} kcal · ${suggestion.proteinGrams} g protein',
                        style: const TextStyle(
                          color: AppColors.softGreen,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_outward_rounded, color: AppColors.lime),
              ],
            ),
          ),
        ),
      );
    } catch (_) {
      return const SizedBox.shrink();
    }
  }
}

class _DiaryMacroTile extends StatelessWidget {
  const _DiaryMacroTile({
    required this.label,
    required this.consumed,
    required this.goal,
    required this.color,
  });

  final String label;
  final int consumed;
  final int goal;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final progress = goal > 0 ? (consumed / goal).clamp(0.0, 1.0) : 0.0;
    return Container(
      padding: EdgeInsets.all(AppResponsive.value(context, 9)),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 10),
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 3)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$consumed / $goal g',
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 11.5),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 5)),
          ClipRRect(
            borderRadius: BorderRadius.circular(100),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              backgroundColor: Colors.white.withValues(alpha: 0.7),
              valueColor: const AlwaysStoppedAnimation(AppColors.green),
            ),
          ),
        ],
      ),
    );
  }
}
