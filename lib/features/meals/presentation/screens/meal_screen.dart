import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/allergens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../nutrition/presentation/bloc/food_catalog_bloc.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';
import '../../domain/entities/logged_meal.dart';
import '../../domain/entities/meal_draft.dart';
import '../../domain/entities/meal_food_item.dart';
import '../bloc/meals_bloc.dart';
import '../../../../core/widgets/app_primary_pill_button.dart';
import '../../../../core/widgets/app_flow_header.dart';
import '../widgets/meal_prompt_dialogs.dart';
import '../widgets/meal_review_widgets.dart';
import '../widgets/meal_saved_sheet.dart';
import '../../../../core/utils/kitchen_units.dart';
import '../../domain/services/meal_slot_resolver.dart';

/// Route screen for reviewing, adjusting, and saving scanned or manual meals
/// (Figma "Edit Entry", 206:7560).
class MealScreen extends StatefulWidget {
  const MealScreen({super.key, this.onAddFood, this.onConfirm, this.mode});

  final VoidCallback? onAddFood;
  final VoidCallback? onConfirm;
  final String? mode;

  static const double _headerHeight = AppFlowHeader.height;

  @override
  State<MealScreen> createState() => _MealScreenState();
}

class _MealScreenState extends State<MealScreen> {
  int? _handledSaveCounter;

  /// Meals state when "Confirm & save" was tapped; non-null while that save is
  /// in progress, which disables the action against repeated taps.
  MealsState? _stateAtConfirmStart;

  /// The new meal last confirmed here. After the save the bloc clears its
  /// draft; this copy stays on screen behind the Meal saved popup instead of
  /// an empty form (owner report, 2026-12-04).
  MealDraft? _confirmedDraft;

  Widget _header({
    required bool isEditing,
    required bool isScan,
    bool isSaved = false,
  }) {
    final text = mealReviewHeaderText(
      isEditing: isEditing,
      isScan: isScan,
      isSaved: isSaved,
    );
    return AppFlowHeader(
      title: text.title,
      subtitle: text.subtitle,
      onBack: () => Navigator.maybePop(context),
    );
  }

  void _confirmSave(MealDraft draft) {
    if (draft.foods.isEmpty) {
      AppToast.show(
        context,
        message: 'Add at least one food item first.',
        type: AppToastType.warning,
      );
      return;
    }
    if (!draft.foods.any((f) => f.numericAmount > 0)) {
      AppToast.show(
        context,
        message: 'Enter a portion amount greater than zero.',
        type: AppToastType.warning,
      );
      return;
    }
    // New meals are saved here too: "Confirm" logs the meal and the Meal
    // saved popup follows (owner request, 2026-12-03).
    final bloc = context.read<MealsBloc>();
    setState(() {
      _stateAtConfirmStart = bloc.state;
      _confirmedDraft = draft.isEditing ? null : draft;
    });
    bloc.add(const MealDraftConfirmed());
  }

  /// The Meal saved popup. Its buttons open the Diary or Home; closing it
  /// otherwise returns Home too, instead of an empty review form.
  Future<void> _showSaved(GoRouter router, LoggedMeal saved) async {
    final chose = await showMealSavedConfirmation(context, savedMeal: saved);
    if (!chose && mounted) router.go('/home');
  }

  /// Ends an in-flight save. Returns true when [state] was its failure, which
  /// is then reported here instead of by the generic failure toast.
  bool _settleSaveInFlight(MealsState state) {
    final start = _stateAtConfirmStart;
    if (start == null || identical(state, start)) return false;
    if (state.saveCounter > start.saveCounter) {
      setState(() => _stateAtConfirmStart = null);
      return false;
    }
    if (state.status != MealsStatus.failure) return false;
    // Re-enables "Confirm & save" so the user can fix the draft or retry.
    setState(() {
      _stateAtConfirmStart = null;
      _confirmedDraft = null;
    });
    final message = state.message ?? '';
    final isStorageFailure =
        message.isEmpty || message.startsWith('Unable to save');
    AppToast.show(
      context,
      message: isStorageFailure
          ? 'Couldn’t save this meal. Try again.'
          : message,
      type: isStorageFailure ? AppToastType.error : AppToastType.warning,
    );
    return true;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bloc = _maybeMealsBloc(context);
      if (bloc == null) return;
      _handledSaveCounter = bloc.state.saveCounter;
      if (bloc.state.draft == null) {
        bloc.add(const MealManualDraftStarted());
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

  Set<String> _userAllergies(BuildContext context) {
    try {
      return context.read<OnboardingBloc>().state.profile.activeAllergies;
    } catch (_) {
      return const {};
    }
  }

  @override
  Widget build(BuildContext context) {
    final mealsBloc = _maybeMealsBloc(context);
    if (mealsBloc == null) {
      final fallbackDraft = MealDraft(
        name: 'Chicken & quinoa bowl',
        category: 'Dinner',
        loggedAt: DateTime.now(),
        imageUrl: '',
        foods: const [
          MealFoodItem(
            name: 'Grilled chicken',
            amount: '100',
            caloriesPer100g: 165,
            proteinPer100g: 31,
            carbsPer100g: 0,
            fatPer100g: 3.6,
          ),
        ],
        source: 'scan',
      );
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppSystemUi.greenHeader,
        child: AppOverlayScaffold(
          header: _header(isEditing: false, isScan: true),
          body: _MealReviewBody(
            headerHeight: MealScreen._headerHeight,
            draft: fallbackDraft,
            userAllergies: const {},
            checkingFood: false,
            onAddFood: widget.onAddFood,
            onConfirm:
                widget.onConfirm ??
                () => AppToast.show(
                  context,
                  message: 'Confirmed draft preview.',
                  type: AppToastType.info,
                ),
          ),
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: BlocListener<MealsBloc, MealsState>(
        // Feedback about a typed food the AI checked (or could not check).
        listenWhen: (previous, current) =>
            current.noticeCounter > previous.noticeCounter &&
            current.notice != null,
        listener: (context, state) => AppToast.show(
          context,
          message: state.notice!,
          type: AppToastType.warning,
        ),
        child: BlocConsumer<MealsBloc, MealsState>(
          listener: (context, state) {
            // Saves started here: a diary meal edited, or a new meal confirmed
            // (owner request, 2026-12-03: no Meal details step).
            final startedHere = _stateAtConfirmStart != null;
            if (_settleSaveInFlight(state)) return;
            // Meal details on top reports its own save failures.
            final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
            if (state.status == MealsStatus.failure &&
                state.message != null &&
                isCurrent) {
              AppToast.show(
                context,
                message: state.message!,
                type: AppToastType.error,
              );
            } else if (startedHere &&
                _handledSaveCounter != null &&
                state.saveCounter > _handledSaveCounter!) {
              _handledSaveCounter = state.saveCounter;
              final router = GoRouter.maybeOf(context);
              final saved = state.lastSavedMeal;
              if (router != null) {
                if (widget.mode == 'edit') {
                  AppToast.show(
                    context,
                    message: 'Meal updated in your diary.',
                    type: AppToastType.success,
                  );
                  // Back to Home, where the updated totals show.
                  router.go('/home');
                } else if (saved != null) {
                  _showSaved(router, saved);
                } else {
                  AppToast.show(
                    context,
                    message: 'Saved to your diary. Home & Progress updated.',
                    type: AppToastType.success,
                  );
                  router.go('/home');
                }
              } else {
                AppToast.show(
                  context,
                  message: 'Saved to your diary. Home & Progress updated.',
                  type: AppToastType.success,
                );
                Navigator.maybePop(context);
              }
            }
          },
          builder: (context, state) {
            // Once saved, the confirmed meal stays visible (read-only) while
            // the Meal saved popup is open.
            final showingSaved = state.draft == null && _confirmedDraft != null;
            final draft =
                state.draft ??
                _confirmedDraft ??
                MealDraft(
                  name: 'New meal',
                  category: MealSlotResolver.nextSlot(
                    state.meals,
                    DateTime.now(),
                  ),
                  loggedAt: DateTime.now(),
                  imageUrl: '',
                  foods: const [],
                );
            final allergies = _userAllergies(context);
            final saving = _stateAtConfirmStart != null;

            return AppOverlayScaffold(
              header: _header(
                isEditing: draft.isEditing,
                isScan: draft.source == 'scan',
                isSaved: showingSaved,
              ),
              body: _MealReviewBody(
                headerHeight: MealScreen._headerHeight,
                draft: draft,
                userAllergies: allergies,
                checkingFood: state.checkingFood,
                onAddFood: widget.onAddFood,
                onConfirm: showingSaved
                    ? null
                    : widget.onConfirm ??
                          (saving ? null : () => _confirmSave(draft)),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _MealReviewBody extends StatelessWidget {
  const _MealReviewBody({
    required this.headerHeight,
    required this.draft,
    required this.userAllergies,
    required this.checkingFood,
    required this.onAddFood,
    required this.onConfirm,
  });

  final double headerHeight;
  final MealDraft draft;
  final Set<String> userAllergies;

  /// A typed food name is being checked; adding another waits.
  final bool checkingFood;
  final VoidCallback? onAddFood;

  /// Saves the draft; null disables the action (a save is in progress).
  final VoidCallback? onConfirm;

  @override
  Widget build(BuildContext context) {
    final topPadding =
        AppOverlayScaffold.contentTop(context, headerHeight) +
        AppResponsive.value(context, 22);
    final nutrition = draft.nutrition;
    final warningItems = draft.warningItems;
    final allergenMatches = <String>{};
    for (final food in draft.foods) {
      for (final allergen in Allergens.matchingIn(food.allergens, [
        food.name,
      ], userAllergies)) {
        allergenMatches.add('${food.name} ($allergen)');
      }
    }

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppResponsive.value(context, 20),
        topPadding,
        AppResponsive.value(context, 20),
        MediaQuery.paddingOf(context).bottom + AppResponsive.value(context, 24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MealInfoCard(
            mealName: draft.name,
            category: draft.category,
            timeLabel: draft.formatTimeLabel(),
            imageUrl: draft.imageUrl,
            photoBytes: draft.photoBytes,
            onEditName: () => _showNameDialog(context, draft.name),
            onSelectCategory: () =>
                _showCategoryPicker(context, draft.category),
            onSelectTime: () => _showTimePicker(context, draft.loggedAt),
          ),
          if (draft.scanNote != null && draft.scanNote!.isNotEmpty) ...[
            SizedBox(height: AppResponsive.value(context, 12)),
            Text(
              '${draft.scanNote!} Check the foods and amounts below before '
              'saving.',
              style: TextStyle(
                color: AppColors.mutedGreen,
                fontSize: AppResponsive.font(context, 12),
                height: 1.4,
              ),
            ),
          ],
          SizedBox(height: AppResponsive.value(context, 15)),
          Semantics(
            header: true,
            child: Text(
              'Foods & portions',
              style: TextStyle(
                fontSize: AppResponsive.font(context, 18),
                fontWeight: FontWeight.w800,
                color: AppColors.darkGreen,
              ),
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 4)),
          Text(
            draft.foods.isEmpty
                ? 'Tap "Add a food" below to build your meal and calculate macros.'
                : 'Correct detected foods and portions before saving.',
            style: TextStyle(
              fontSize: AppResponsive.font(context, 13),
              color: AppColors.mutedGreen,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 12)),
          if (draft.foods.isEmpty)
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(AppResponsive.value(context, 20)),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(
                  AppResponsive.value(context, 18),
                ),
                border: Border.all(color: AppColors.softGreen, width: 1.2),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.restaurant_menu_rounded,
                    color: AppColors.green,
                    size: AppResponsive.value(context, 32),
                  ),
                  SizedBox(height: AppResponsive.value(context, 8)),
                  Text(
                    'No foods added yet',
                    style: TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: AppResponsive.font(context, 14),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: AppResponsive.value(context, 4)),
                  Text(
                    'Pick from our nutrition database or add a custom item.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.mutedGreen,
                      fontSize: AppResponsive.font(context, 12),
                    ),
                  ),
                ],
              ),
            )
          else
            ...List.generate(draft.foods.length, (index) {
              final item = draft.foods[index];
              return Padding(
                padding: EdgeInsets.only(
                  bottom: AppResponsive.value(context, 9),
                ),
                child: FoodItemCard(
                  item: item,
                  onEditFood: () =>
                      _showEditFoodNameDialog(context, index, item),
                  onEditAmount: () =>
                      _showEditAmountDialog(context, index, item),
                  onSelectUnit: () => _showUnitPicker(context, index, item),
                  onDelete: () {
                    context.read<MealsBloc>().add(MealDraftFoodRemoved(index));
                  },
                ),
              );
            }),
          SizedBox(height: AppResponsive.value(context, 1)),
          SizedBox(
            width: double.infinity,
            height: AppResponsive.value(context, 43),
            child: OutlinedButton.icon(
              onPressed: checkingFood
                  ? null
                  : onAddFood ??
                        () {
                          final router = GoRouter.maybeOf(context);
                          if (router != null) {
                            // An ingredient the scan or entry missed, added as a
                            // new row in place (not another meal).
                            _addMissedFood(context);
                          } else {
                            _showFoodPickerSheet(context);
                          }
                        },
              icon: checkingFood
                  ? SizedBox.square(
                      dimension: AppResponsive.value(context, 18),
                      child: const CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.darkGreen,
                      ),
                    )
                  : Icon(
                      Icons.add_rounded,
                      size: AppResponsive.value(context, 22),
                    ),
              label: Text(
                checkingFood
                    ? 'Checking food…'
                    : draft.foods.isEmpty
                    ? 'Add a food'
                    : 'Add a missed food',
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 15),
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: AppColors.cream,
                foregroundColor: AppColors.darkGreen,
                // Stays readable while a typed food is being checked.
                disabledForegroundColor: AppColors.mutedGreen,
                side: const BorderSide(color: AppColors.borderGreen),
                shape: const StadiumBorder(),
              ),
            ),
          ),
          if (allergenMatches.isNotEmpty) ...[
            SizedBox(height: AppResponsive.value(context, 17)),
            PortionWarningCard(
              title: 'Allergen alert: ${allergenMatches.join(', ')}',
              subtitle:
                  'Matches your saved allergy settings. Review or remove before eating.',
            ),
          ] else if (warningItems.isNotEmpty) ...[
            SizedBox(height: AppResponsive.value(context, 17)),
            PortionWarningCard(
              title:
                  '${warningItems.map((e) => e.name).join(', ')} portion may need checking',
              subtitle: 'Check the amount before saving.',
            ),
          ],
          SizedBox(height: AppResponsive.value(context, 17)),
          MealNutritionBreakdown(nutrition: nutrition),
          SizedBox(height: AppResponsive.value(context, 18)),
          Text(
            'Nutrition values are estimates, not medical advice.',
            style: TextStyle(
              fontSize: AppResponsive.font(context, 13),
              color: AppColors.mutedGreen,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 16)),
          AppPrimaryPillButton(
            label: draft.isEditing ? 'Update meal' : 'Confirm',
            icon: Icons.check_rounded,
            onPressed: onConfirm,
          ),
          SizedBox(height: AppResponsive.value(context, 12)),
          Center(
            child: Text(
              'Saving adds this meal to your daily totals.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: AppResponsive.font(context, 13),
                color: AppColors.mutedGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _addMissedFood(BuildContext context) async {
    final item = await showAddMissedFoodDialog(context);
    if (item == null || !context.mounted) return;
    context.read<MealsBloc>().add(MealDraftFoodAdded(item));
  }

  Future<void> _showNameDialog(BuildContext context, String current) async {
    final result = await showMealTextPrompt(
      context,
      title: 'Meal name',
      initialValue: current,
      hintText: 'e.g. Grilled chicken bowl',
    );
    if (result != null && result.isNotEmpty && context.mounted) {
      context.read<MealsBloc>().add(MealDraftMetadataUpdated(name: result));
    }
  }

  Future<void> _showCategoryPicker(BuildContext context, String current) async {
    const categories = ['Breakfast', 'Lunch', 'Dinner', 'Snack'];
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Select meal occasion',
                style: TextStyle(
                  color: AppColors.darkGreen,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              ...categories.map(
                (cat) => ListTile(
                  title: Text(cat),
                  trailing: cat == current
                      ? const Icon(
                          Icons.check_circle,
                          color: AppColors.darkGreen,
                        )
                      : null,
                  onTap: () => Navigator.pop(sheetContext, cat),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && context.mounted) {
      context.read<MealsBloc>().add(MealDraftMetadataUpdated(category: picked));
    }
  }

  Future<void> _showTimePicker(BuildContext context, DateTime current) async {
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (pickedTime != null && context.mounted) {
      final next = DateTime(
        current.year,
        current.month,
        current.day,
        pickedTime.hour,
        pickedTime.minute,
      );
      context.read<MealsBloc>().add(MealDraftMetadataUpdated(loggedAt: next));
    }
  }

  Future<void> _showEditFoodNameDialog(
    BuildContext context,
    int index,
    MealFoodItem item,
  ) async {
    final result = await showMealTextPrompt(
      context,
      title: 'Rename food item',
      initialValue: item.name,
      hintText: 'Food name',
    );
    if (result != null && result.isNotEmpty && context.mounted) {
      context.read<MealsBloc>().add(
        MealDraftFoodUpdated(index: index, name: result),
      );
    }
  }

  Future<void> _showEditAmountDialog(
    BuildContext context,
    int index,
    MealFoodItem item,
  ) async {
    final result = await showMealTextPrompt(
      context,
      title: 'Portion (${unitLabel(item.unit)})',
      initialValue: item.amount,
      hintText: 'Enter amount in ${unitLabel(item.unit)}',
      confirmLabel: 'Update',
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
    );
    if (result != null && context.mounted) {
      final parsed = double.tryParse(result);
      if (parsed == null || parsed <= 0) {
        AppToast.show(
          context,
          message: 'Please enter a valid positive number.',
          type: AppToastType.warning,
        );
        return;
      }
      context.read<MealsBloc>().add(
        MealDraftFoodUpdated(index: index, amount: result, warning: false),
      );
    }
  }

  Future<void> _showUnitPicker(
    BuildContext context,
    int index,
    MealFoodItem item,
  ) async {
    const units = ['g', 'ml', 'serving', 'piece', 'tbsp'];
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Unit for ${item.name}',
                style: const TextStyle(
                  color: AppColors.darkGreen,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              ...units.map(
                (unit) => ListTile(
                  title: Text(unitLabel(unit)),
                  trailing: unit == item.unit
                      ? const Icon(
                          Icons.check_circle,
                          color: AppColors.darkGreen,
                        )
                      : null,
                  onTap: () => Navigator.pop(sheetContext, unit),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && context.mounted) {
      context.read<MealsBloc>().add(
        MealDraftFoodUpdated(index: index, unit: picked, warning: false),
      );
    }
  }

  Future<void> _showFoodPickerSheet(BuildContext context) async {
    final mealsBloc = context.read<MealsBloc>();
    final catalogBloc = context.read<FoodCatalogBloc>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => BlocProvider.value(
        value: catalogBloc,
        child: _FoodPickerSheet(
          onFoodPicked: (food) {
            mealsBloc.add(MealDraftFoodAdded(food));
            Navigator.pop(sheetContext);
          },
        ),
      ),
    );
  }
}

class _FoodPickerSheet extends StatefulWidget {
  const _FoodPickerSheet({required this.onFoodPicked});

  final ValueChanged<MealFoodItem> onFoodPicked;

  @override
  State<_FoodPickerSheet> createState() => _FoodPickerSheetState();
}

class _FoodPickerSheetState extends State<_FoodPickerSheet> {
  final TextEditingController _queryController = TextEditingController();

  @override
  void initState() {
    super.initState();
    context.read<FoodCatalogBloc>().add(const FoodCatalogStarted());
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  void _onSearch(String query) =>
      context.read<FoodCatalogBloc>().add(FoodCatalogSearched(query));

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.9,
      builder: (_, scrollController) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.viewInsetsOf(context).bottom + 20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Add food item',
                style: TextStyle(
                  color: AppColors.darkGreen,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _queryController,
                onChanged: _onSearch,
                decoration: InputDecoration(
                  hintText: 'Search chicken, oats, yogurt, avocado...',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.softGreen),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: BlocBuilder<FoodCatalogBloc, FoodCatalogState>(
                  builder: (context, catalog) {
                    final results = catalog.foods;
                    return results.isEmpty
                        ? Center(
                            child: TextButton.icon(
                              onPressed: () {
                                final customName = _queryController.text.trim();
                                if (customName.isEmpty) return;
                                widget.onFoodPicked(
                                  MealFoodItem(
                                    name: customName,
                                    amount: '100',
                                    caloriesPer100g: 150,
                                    proteinPer100g: 8,
                                    carbsPer100g: 18,
                                    fatPer100g: 5,
                                  ),
                                );
                              },
                              icon: const Icon(Icons.add_circle_outline),
                              label: Text(
                                'Add "${_queryController.text.trim()}" (150 kcal / 100g)',
                              ),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollController,
                            itemCount: results.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, index) {
                              final ref = results[index];
                              final preview = ref.calculateFor(
                                ref.defaultAmount,
                                ref.defaultUnit,
                              );
                              return ListTile(
                                tileColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: const BorderSide(
                                    color: AppColors.softGreen,
                                  ),
                                ),
                                title: Text(
                                  ref.name,
                                  style: const TextStyle(
                                    color: AppColors.darkGreen,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  '${ref.defaultAmount.toStringAsFixed(0)} ${ref.defaultUnit} · '
                                  '${preview.calories} kcal · '
                                  '${preview.protein.round()}g P',
                                  style: const TextStyle(
                                    color: AppColors.mutedGreen,
                                    fontSize: 12,
                                  ),
                                ),
                                trailing: const Icon(
                                  Icons.add_circle_rounded,
                                  color: AppColors.green,
                                ),
                                onTap: () {
                                  widget.onFoodPicked(
                                    MealFoodItem(
                                      name: ref.name,
                                      amount: ref.defaultAmount.toStringAsFixed(
                                        0,
                                      ),
                                      unit: ref.defaultUnit,
                                      caloriesPer100g: ref.caloriesPer100g,
                                      proteinPer100g: ref.proteinPer100g,
                                      carbsPer100g: ref.carbsPer100g,
                                      fatPer100g: ref.fatPer100g,
                                      gramsPerServing: ref.gramsPerServing,
                                      gramsPerPiece: ref.gramsPerPiece,
                                      allergens: ref.allergens,
                                    ),
                                  );
                                },
                              );
                            },
                          );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
