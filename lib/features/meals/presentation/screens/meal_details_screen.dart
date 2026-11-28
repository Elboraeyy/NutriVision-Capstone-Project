import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../domain/entities/logged_meal.dart';
import '../../domain/entities/meal_food_item.dart';
import '../../domain/entities/meal_nutrition.dart';
import '../bloc/meals_bloc.dart';
import '../widgets/meal_details_widgets.dart';
import '../widgets/meal_saved_sheet.dart';

/// Thin route screen displaying logged meal details, macros, and ingredients.
class MealDetailsScreen extends StatefulWidget {
  const MealDetailsScreen({super.key, this.mealId, this.mode});

  final String? mealId;
  final String? mode;

  static const double _headerHeight = AppResponsive.standardHeaderHeight;

  @override
  State<MealDetailsScreen> createState() => _MealDetailsScreenState();
}

class _MealDetailsScreenState extends State<MealDetailsScreen> {
  int? _handledDeleteCounter;
  int? _handledSaveCounter;

  bool get _isScanReview => widget.mode == 'scan';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bloc = _maybeMealsBloc(context);
      if (bloc == null) return;
      _handledDeleteCounter = bloc.state.deleteCounter;
      _handledSaveCounter = bloc.state.saveCounter;
      if (_isScanReview) {
        if (bloc.state.draft == null) {
          bloc.add(const MealScanDraftPrepared());
        }
      } else if (widget.mealId != null && widget.mealId!.isNotEmpty) {
        bloc.add(MealSelected(widget.mealId!));
      }
    });
  }

  MealsBloc? _maybeMealsBloc(BuildContext context) {
    try {
      return context.read<MealsBloc>();
    } catch (_) {
      return null;
    }
  }

  static const _fallbackMeal = LoggedMeal(
    id: 'fallback-meal',
    name: 'Chicken & quinoa bowl',
    category: 'Lunch',
    timeLabel: 'Today · 12:30 PM',
    servingLabel: '1 bowl · Logged at 12:30 PM',
    imageUrl: 'assets/images/Chicken and quinoa bowl.png',
    nutrition: MealNutrition(
      calories: 520,
      protein: '40 g',
      carbs: '54 g',
      fat: '16 g',
    ),
    foods: [
      MealFoodItem(name: 'Grilled chicken', amount: '100'),
      MealFoodItem(name: 'Cooked quinoa', amount: '150'),
      MealFoodItem(name: 'Avocado', amount: '40', warning: true),
      MealFoodItem(name: 'Mixed vegetables', amount: '80'),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final bloc = _maybeMealsBloc(context);
    if (bloc == null) {
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppSystemUi.greenHeader,
        child: AppOverlayScaffold(
          header: MealDetailsHeader(
            headerHeight: MealDetailsScreen._headerHeight,
            subtitle: formatMealHeaderSubtitle(_fallbackMeal),
          ),
          body: _MealDetailsBody(
            headerHeight: MealDetailsScreen._headerHeight,
            meal: _fallbackMeal,
            onEdit: () {},
            onDeleteConfirmed: () {},
          ),
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: BlocConsumer<MealsBloc, MealsState>(
        listener: (context, state) {
          if (_handledDeleteCounter != null &&
              state.deleteCounter > _handledDeleteCounter!) {
            _handledDeleteCounter = state.deleteCounter;
            AppToast.show(
              context,
              message: 'Meal removed from your diary.',
              type: AppToastType.success,
            );
            final router = GoRouter.maybeOf(context);
            if (router != null) {
              if (context.canPop()) {
                context.pop();
              } else {
                router.go('/home');
              }
            } else {
              Navigator.maybePop(context);
            }
          }
          if (_isScanReview &&
              _handledSaveCounter != null &&
              state.saveCounter > _handledSaveCounter!) {
            _handledSaveCounter = state.saveCounter;
            if (ModalRoute.of(context)?.isCurrent == true &&
                state.lastSavedMeal != null) {
              showMealSavedConfirmation(
                context,
                savedMeal: state.lastSavedMeal!,
              );
            }
          }
        },
        builder: (context, state) {
          LoggedMeal? meal;
          if (_isScanReview) {
            meal =
                state.draft?.toLoggedMeal(id: 'scan_preview') ??
                state.lastSavedMeal ??
                _fallbackMeal;
          } else {
            if (widget.mealId != null && widget.mealId!.isNotEmpty) {
              for (final candidate in state.meals) {
                if (candidate.id == widget.mealId) {
                  meal = candidate;
                  break;
                }
              }
            }
            meal ??=
                state.selectedMeal ??
                (state.meals.isNotEmpty ? state.meals.first : null);
          }

          if (meal == null) {
            return AppOverlayScaffold(
              header: const MealDetailsHeader(
                headerHeight: MealDetailsScreen._headerHeight,
                subtitle: 'No meal selected',
              ),
              body: Center(
                child: Padding(
                  padding: EdgeInsets.all(AppResponsive.value(context, 24)),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.restaurant_menu_rounded,
                        color: AppColors.mutedGreen,
                        size: 48,
                      ),
                      SizedBox(height: AppResponsive.value(context, 12)),
                      const Text(
                        'No logged meal found.',
                        style: TextStyle(
                          color: AppColors.darkGreen,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          return AppOverlayScaffold(
            header: MealDetailsHeader(
              headerHeight: MealDetailsScreen._headerHeight,
              subtitle: formatMealHeaderSubtitle(meal),
              badgeLabel: _isScanReview ? 'AI DETECTED' : 'LOGGED MEAL',
            ),
            body: _MealDetailsBody(
              headerHeight: MealDetailsScreen._headerHeight,
              meal: meal,
              isScanReview: _isScanReview,
              statusLabel: _isScanReview
                  ? 'AI scan review · Not yet in diary'
                  : null,
              nutritionSubtitle: _isScanReview
                  ? 'Calculated from detected items'
                  : 'Calculated from logged items',
              onConfirmSave: _isScanReview
                  ? () => context.read<MealsBloc>().add(
                      const MealDraftConfirmed(),
                    )
                  : null,
              onEdit: () {
                if (_isScanReview) {
                  if (context.read<MealsBloc>().state.draft == null) {
                    context.read<MealsBloc>().add(
                      const MealScanDraftPrepared(),
                    );
                  }
                  GoRouter.maybeOf(context)?.pushNamed(
                    'meal-review',
                    queryParameters: {'mode': 'scan'},
                  );
                  return;
                }
                context.read<MealsBloc>().add(MealEditDraftStarted(meal!));
                GoRouter.maybeOf(
                  context,
                )?.pushNamed('meal-review', queryParameters: {'mode': 'edit'});
              },
              onDeleteConfirmed: () {
                context.read<MealsBloc>().add(MealDeleteRequested(meal!.id));
              },
            ),
          );
        },
      ),
    );
  }
}

class _MealDetailsBody extends StatelessWidget {
  const _MealDetailsBody({
    required this.headerHeight,
    required this.meal,
    required this.onEdit,
    required this.onDeleteConfirmed,
    this.isScanReview = false,
    this.statusLabel,
    this.nutritionSubtitle = 'Calculated from logged items',
    this.onConfirmSave,
  });

  final double headerHeight;
  final LoggedMeal meal;
  final VoidCallback onEdit;
  final VoidCallback onDeleteConfirmed;
  final bool isScanReview;
  final String? statusLabel;
  final String nutritionSubtitle;
  final VoidCallback? onConfirmSave;

  @override
  Widget build(BuildContext context) {
    final topPadding =
        AppOverlayScaffold.contentTop(context, headerHeight) +
        AppResponsive.value(context, 14);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppResponsive.value(context, 18),
        topPadding,
        AppResponsive.value(context, 18),
        AppResponsive.value(context, 32),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MealHeroImage(imageUrl: meal.imageUrl),
          SizedBox(height: AppResponsive.value(context, 14)),
          MealTitleSection(meal: meal, statusLabel: statusLabel),
          SizedBox(height: AppResponsive.value(context, 16)),
          MealNutritionBreakdownCard(
            nutrition: meal.nutrition,
            subtitle: nutritionSubtitle,
          ),
          SizedBox(height: AppResponsive.value(context, 18)),
          MealIngredientsSection(foods: meal.foods),
          SizedBox(height: AppResponsive.value(context, 16)),
          Text(
            'Nutrition is estimated from the listed foods and portions. '
            'Ingredients, brands and preparation can change the values.',
            style: TextStyle(
              fontSize: AppResponsive.font(context, 11),
              height: 1.45,
              color: AppColors.mutedGreen,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 20)),
          MealActionButtons(
            onEdit: onEdit,
            onDeleteConfirmed: onDeleteConfirmed,
            isScanReview: isScanReview,
            onConfirmSave: onConfirmSave,
          ),
          SizedBox(height: AppResponsive.value(context, 10)),
          Center(
            child: Text(
              'Nutrition estimates, not medical advice.',
              style: TextStyle(
                fontSize: AppResponsive.font(context, 11),
                color: AppColors.mutedGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
