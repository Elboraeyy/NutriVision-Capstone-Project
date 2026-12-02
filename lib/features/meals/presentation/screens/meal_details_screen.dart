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
import '../../../../core/widgets/app_flow_header.dart';
import '../widgets/meal_saved_sheet.dart';

/// Thin route screen displaying logged meal details, macros, and ingredients,
/// matching the Figma "Meal Details" frame (206:6964). With `mode=review`
/// (or `mode=scan`) it is the last step of the add flow: it shows the current
/// draft with "Confirm & save" and "Delete meal" before anything is in the
/// diary. With
/// `mode=planned` it shows [plannedMeal] (a planned, not yet eaten meal from
/// the Meal Plan) read-only, without edit or delete actions.
class MealDetailsScreen extends StatefulWidget {
  const MealDetailsScreen({
    super.key,
    this.mealId,
    this.mode,
    this.plannedMeal,
  });

  final String? mealId;
  final String? mode;

  /// The planned meal shown in `mode=planned`; it is not a diary entry.
  final LoggedMeal? plannedMeal;

  /// Flow header height below the status bar at the 390 reference width.
  static const double headerHeight = 140;

  @override
  State<MealDetailsScreen> createState() => _MealDetailsScreenState();
}

class _MealDetailsScreenState extends State<MealDetailsScreen> {
  int? _handledDeleteCounter;
  int? _handledSaveCounter;

  /// Meals state when "Confirm & save" was tapped in review; non-null while
  /// that save is in progress, which disables the action against double taps.
  MealsState? _stateAtConfirmStart;

  /// Set once the reviewed meal was saved, so it cannot be added again here.
  bool _scanSaved = false;

  bool get _isScanReview => widget.mode == 'scan' || widget.mode == 'review';
  bool get _isPlannedView => widget.mode == 'planned';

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
        if (widget.mode == 'scan' && bloc.state.draft == null) {
          bloc.add(const MealManualDraftStarted());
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

  void _goBack() => Navigator.maybePop(context);

  Widget _header(String subtitle) => AppFlowHeader(
    title: 'Meal details',
    subtitle: subtitle,
    bodyHeight: MealDetailsScreen.headerHeight,
    onBack: _goBack,
  );

  void _confirmScanSave() {
    final bloc = context.read<MealsBloc>();
    setState(() => _stateAtConfirmStart = bloc.state);
    bloc.add(const MealDraftConfirmed());
  }

  /// "Delete meal" in review: nothing was saved, so the draft is discarded.
  void _discardReview() {
    final bloc = context.read<MealsBloc>();
    AppToast.show(
      context,
      message: 'Meal deleted. Nothing was added to your diary.',
      type: AppToastType.info,
    );
    GoRouter.maybeOf(context)?.go('/home');
    bloc.add(const MealDraftCleared());
  }

  void _onMealsChanged(BuildContext context, MealsState state) {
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

    final start = _stateAtConfirmStart;
    if (start != null && !identical(state, start)) {
      if (state.saveCounter > start.saveCounter) {
        setState(() {
          _stateAtConfirmStart = null;
          _scanSaved = true;
        });
      } else if (state.status == MealsStatus.failure) {
        // Re-enables "Confirm & save" so the user can retry right away.
        setState(() => _stateAtConfirmStart = null);
        final message = state.message ?? '';
        AppToast.show(
          context,
          message: message.isEmpty || message.startsWith('Unable to save')
              ? 'Couldn’t add this meal to your diary. Try again.'
              : message,
          type: AppToastType.error,
        );
      }
    }

    if (_isScanReview &&
        _handledSaveCounter != null &&
        state.saveCounter > _handledSaveCounter!) {
      _handledSaveCounter = state.saveCounter;
      if (ModalRoute.of(context)?.isCurrent == true &&
          state.lastSavedMeal != null) {
        showMealSavedConfirmation(context, savedMeal: state.lastSavedMeal!);
      }
    }
  }

  /// Read-only details of a planned meal; nothing here changes the diary.
  Widget _buildPlannedView() {
    final planned = widget.plannedMeal;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: AppOverlayScaffold(
        header: _header(
          planned == null
              ? 'No meal selected'
              : 'Planned · ${planned.timeLabel}',
        ),
        body: planned == null
            ? const _NoMealFound(message: 'This planned meal is unavailable.')
            : _MealDetailsBody(
                meal: planned,
                readOnly: true,
                onEdit: () {},
                onDeleteConfirmed: () {},
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isPlannedView) return _buildPlannedView();
    final bloc = _maybeMealsBloc(context);
    if (bloc == null) {
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppSystemUi.greenHeader,
        child: AppOverlayScaffold(
          header: _header(formatMealHeaderSubtitle(_fallbackMeal)),
          body: _MealDetailsBody(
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
        listener: _onMealsChanged,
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
              header: _header('No meal selected'),
              body: const _NoMealFound(),
            );
          }

          final saving = _stateAtConfirmStart != null;
          final selected = meal;
          return AppOverlayScaffold(
            header: _header(formatMealHeaderSubtitle(selected)),
            body: _MealDetailsBody(
              meal: selected,
              isScanReview: _isScanReview,
              scanSaved: _scanSaved,
              onConfirmSave: _isScanReview && !saving && !_scanSaved
                  ? _confirmScanSave
                  : null,
              primaryLabelOverride: _scanSaved ? 'Added to diary' : null,
              // Review mode has no edit action: Back returns to the editor.
              onEdit: () {
                final mealsBloc = context.read<MealsBloc>();
                mealsBloc.add(MealEditDraftStarted(selected));
                GoRouter.maybeOf(
                  context,
                )?.pushNamed('meal-review', queryParameters: {'mode': 'edit'});
              },
              onDeleteConfirmed: () {
                if (_isScanReview) {
                  _discardReview();
                  return;
                }
                context.read<MealsBloc>().add(MealDeleteRequested(selected.id));
              },
            ),
          );
        },
      ),
    );
  }
}

class _NoMealFound extends StatelessWidget {
  const _NoMealFound({this.message = 'No logged meal found.'});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(AppResponsive.value(context, 24)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.restaurant_menu_rounded,
              color: AppColors.mutedGreen,
              size: AppResponsive.value(context, 48),
            ),
            SizedBox(height: AppResponsive.value(context, 12)),
            Text(
              message,
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 16),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MealDetailsBody extends StatelessWidget {
  const _MealDetailsBody({
    required this.meal,
    required this.onEdit,
    required this.onDeleteConfirmed,
    this.isScanReview = false,
    this.scanSaved = false,
    this.onConfirmSave,
    this.primaryLabelOverride,
    this.readOnly = false,
  });

  final LoggedMeal meal;

  /// Hides the edit and delete actions (planned meals).
  final bool readOnly;
  final VoidCallback onEdit;
  final VoidCallback onDeleteConfirmed;
  final bool isScanReview;
  final bool scanSaved;
  final VoidCallback? onConfirmSave;
  final String? primaryLabelOverride;

  ({String label, IconData icon}) get _status {
    if (isScanReview && !scanSaved) {
      return (
        label: 'AI scan review · Not yet in diary',
        icon: Icons.auto_awesome_outlined,
      );
    }
    if (meal.isEaten) {
      return (
        label: 'Eaten · Included in daily totals',
        icon: Icons.check_rounded,
      );
    }
    return (
      label: 'Planned · Not in daily totals',
      icon: Icons.schedule_rounded,
    );
  }

  String get _subtitle =>
      meal.servingLabel.isNotEmpty ? meal.servingLabel : meal.timeLabel;

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final side = AppResponsive.value(context, 20);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        side,
        AppOverlayScaffold.contentTop(context, MealDetailsScreen.headerHeight) +
            AppResponsive.value(context, 20),
        side,
        MediaQuery.paddingOf(context).bottom + AppResponsive.value(context, 32),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MealHeroImage(
            imageUrl: meal.imageUrl,
            semanticLabel: 'Photo of ${meal.name}',
          ),
          SizedBox(height: AppResponsive.value(context, 20)),
          // Figma review frame has no status chip above the title.
          if (!isScanReview) ...[
            MealStatusChip(label: status.label, icon: status.icon),
            SizedBox(height: AppResponsive.value(context, 8)),
          ],
          MealTitleSection(name: meal.name, subtitle: _subtitle),
          SizedBox(height: AppResponsive.value(context, 18)),
          MealNutritionBreakdownCard(nutrition: meal.nutrition),
          SizedBox(height: AppResponsive.value(context, 20)),
          MealIngredientsSection(foods: meal.foods),
          SizedBox(height: AppResponsive.value(context, 20)),
          const MealDetailsFootnote(
            text:
                'Nutrition is estimated from the listed foods and portions. '
                'Ingredients, brands and preparation can change the values.',
          ),
          if (readOnly) ...[
            SizedBox(height: AppResponsive.value(context, 12)),
            const MealDetailsFootnote(
              text:
                  'Planned meal · Use the check on Meal Plan to log it as '
                  'eaten.',
            ),
          ] else ...[
            SizedBox(height: AppResponsive.value(context, 20)),
            MealActionButtons(
              onEdit: onEdit,
              onDeleteConfirmed: onDeleteConfirmed,
              isScanReview: isScanReview,
              onConfirmSave: onConfirmSave,
              primaryLabelOverride: primaryLabelOverride,
            ),
          ],
          SizedBox(height: AppResponsive.value(context, 20)),
          const MealDetailsFootnote(
            text: 'Nutrition estimates, not medical advice.',
          ),
        ],
      ),
    );
  }
}
