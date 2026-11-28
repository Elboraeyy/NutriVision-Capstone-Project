import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../nutrition/data/repositories/in_memory_nutrition_repository.dart';
import '../../../nutrition/domain/entities/food_nutrition_item.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';
import '../../domain/entities/meal_draft.dart';
import '../../domain/entities/meal_food_item.dart';
import '../bloc/meals_bloc.dart';
import '../widgets/meal_review_widgets.dart';
import '../widgets/meal_saved_sheet.dart';

/// Route screen for reviewing, adjusting, and saving scanned or manual meals.
class MealScreen extends StatefulWidget {
  const MealScreen({super.key, this.onAddFood, this.onConfirm, this.mode});

  final VoidCallback? onAddFood;
  final VoidCallback? onConfirm;
  final String? mode;

  static const double _headerHeight = AppResponsive.standardHeaderHeight;

  @override
  State<MealScreen> createState() => _MealScreenState();
}

class _MealScreenState extends State<MealScreen> {
  int? _handledSaveCounter;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bloc = _maybeMealsBloc(context);
      if (bloc == null) return;
      _handledSaveCounter = bloc.state.saveCounter;
      if (bloc.state.draft == null) {
        if (widget.mode == 'scan') {
          bloc.add(const MealScanDraftPrepared());
        } else {
          bloc.add(const MealManualDraftStarted());
        }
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
          header: const MealReviewHeader(
            headerHeight: MealScreen._headerHeight,
          ),
          body: _MealReviewBody(
            headerHeight: MealScreen._headerHeight,
            draft: fallbackDraft,
            userAllergies: const {},
            onAddFood: widget.onAddFood,
            onConfirm: widget.onConfirm,
          ),
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: BlocConsumer<MealsBloc, MealsState>(
        listener: (context, state) {
          if (state.status == MealsStatus.failure && state.message != null) {
            AppToast.show(
              context,
              message: state.message!,
              type: AppToastType.error,
            );
          } else if (_handledSaveCounter != null &&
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
                if (context.canPop()) context.pop();
              } else if (saved != null) {
                showMealSavedConfirmation(context, savedMeal: saved);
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
          final draft =
              state.draft ??
              MealDraft(
                name: 'New meal',
                category: MealDraft.inferCategoryForTime(DateTime.now()),
                loggedAt: DateTime.now(),
                imageUrl: '',
                foods: const [],
              );
          final allergies = _userAllergies(context);

          return AppOverlayScaffold(
            header: MealReviewHeader(
              headerHeight: MealScreen._headerHeight,
              isEditing: draft.isEditing,
              isScan: draft.source == 'scan',
            ),
            body: _MealReviewBody(
              headerHeight: MealScreen._headerHeight,
              draft: draft,
              userAllergies: allergies,
              onAddFood: widget.onAddFood,
              onConfirm: widget.onConfirm,
            ),
          );
        },
      ),
    );
  }
}

class _MealReviewBody extends StatelessWidget {
  const _MealReviewBody({
    required this.headerHeight,
    required this.draft,
    required this.userAllergies,
    required this.onAddFood,
    required this.onConfirm,
  });

  final double headerHeight;
  final MealDraft draft;
  final Set<String> userAllergies;
  final VoidCallback? onAddFood;
  final VoidCallback? onConfirm;

  @override
  Widget build(BuildContext context) {
    final topPadding =
        AppOverlayScaffold.contentTop(context, headerHeight) +
        AppResponsive.value(context, 14);
    final nutrition = draft.nutrition;
    final warningItems = draft.warningItems;
    final allergenMatches = <String>{};
    for (final food in draft.foods) {
      for (final allergen in food.allergens) {
        if (userAllergies.any(
          (u) => u.toLowerCase() == allergen.toLowerCase(),
        )) {
          allergenMatches.add('${food.name} ($allergen)');
        }
      }
    }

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
          MealInfoCard(
            mealName: draft.name,
            category: draft.category,
            timeLabel: draft.formatTimeLabel(),
            imageUrl: draft.imageUrl,
            onEditName: () => _showNameDialog(context, draft.name),
            onSelectCategory: () =>
                _showCategoryPicker(context, draft.category),
            onSelectTime: () => _showTimePicker(context, draft.loggedAt),
          ),
          SizedBox(height: AppResponsive.value(context, 18)),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Foods & portions',
                  style: TextStyle(
                    fontSize: AppResponsive.font(context, 18),
                    fontWeight: FontWeight.w800,
                    color: AppColors.darkGreen,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: AppResponsive.value(context, 9),
                  vertical: AppResponsive.value(context, 4),
                ),
                decoration: BoxDecoration(
                  color: AppColors.softGreen,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  '${draft.foods.length} ${draft.foods.length == 1 ? 'item' : 'items'}',
                  style: TextStyle(
                    fontSize: AppResponsive.font(context, 11),
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGreen,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 4)),
          Text(
            draft.foods.isEmpty
                ? 'Tap "Add a food" below to build your meal and calculate macros.'
                : 'Adjust foods and portions before saving.',
            style: TextStyle(
              fontSize: AppResponsive.font(context, 12),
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
                  bottom: AppResponsive.value(context, 10),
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
          SizedBox(height: AppResponsive.value(context, 12)),
          SizedBox(
            width: double.infinity,
            height: AppResponsive.value(context, 44),
            child: OutlinedButton.icon(
              onPressed:
                  onAddFood ??
                  () {
                    final router = GoRouter.maybeOf(context);
                    if (router != null) {
                      context.pushNamed(
                        'food-entry',
                        queryParameters: {'mode': 'draft'},
                      );
                    } else {
                      _showFoodPickerSheet(context);
                    }
                  },
              icon: Icon(
                Icons.add_rounded,
                size: AppResponsive.value(context, 18),
              ),
              label: Text(
                draft.foods.isEmpty ? 'Add a food' : 'Add a missed food',
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 13),
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.darkGreen,
                side: const BorderSide(color: AppColors.borderGreen),
                shape: const StadiumBorder(),
              ),
            ),
          ),
          if (allergenMatches.isNotEmpty) ...[
            SizedBox(height: AppResponsive.value(context, 16)),
            PortionWarningCard(
              title: 'Allergen alert: ${allergenMatches.join(', ')}',
              subtitle:
                  'Matches your saved allergy settings. Review or remove before eating.',
            ),
          ] else if (warningItems.isNotEmpty) ...[
            SizedBox(height: AppResponsive.value(context, 16)),
            PortionWarningCard(
              title:
                  '${warningItems.map((e) => e.name).join(', ')} portion may need checking',
              subtitle: 'Check the amount before saving.',
            ),
          ],
          SizedBox(height: AppResponsive.value(context, 16)),
          MealNutritionBreakdown(nutrition: nutrition),
          SizedBox(height: AppResponsive.value(context, 14)),
          Text(
            'Nutrition values are calculated from listed portions and are not medical advice.',
            style: TextStyle(
              fontSize: AppResponsive.font(context, 11),
              color: AppColors.mutedGreen,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 18)),
          ConfirmSaveButton(
            label: draft.isEditing ? 'Update meal' : 'Confirm & save',
            onPressed:
                onConfirm ??
                () {
                  if (draft.foods.isEmpty) {
                    AppToast.show(
                      context,
                      message: 'Add at least one food item first.',
                      type: AppToastType.warning,
                    );
                    return;
                  }
                  try {
                    context.read<MealsBloc>().add(const MealDraftConfirmed());
                  } catch (_) {
                    AppToast.show(
                      context,
                      message: 'Confirmed draft preview.',
                      type: AppToastType.info,
                    );
                  }
                },
          ),
          SizedBox(height: AppResponsive.value(context, 10)),
          Center(
            child: Text(
              'Confirmed food updates Diary, Home and Progress together.',
              textAlign: TextAlign.center,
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

  Future<void> _showNameDialog(BuildContext context, String current) async {
    final controller = TextEditingController(text: current);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.cream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Meal name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'e.g. Grilled chicken bowl',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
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
    final controller = TextEditingController(text: item.name);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.cream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Rename food item'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Food name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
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
    final controller = TextEditingController(text: item.amount);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.cream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Portion (${item.unit})'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(hintText: 'Enter amount in ${item.unit}'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Update'),
          ),
        ],
      ),
    );
    controller.dispose();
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
                  title: Text(unit),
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
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => _FoodPickerSheet(
        onFoodPicked: (food) {
          mealsBloc.add(MealDraftFoodAdded(food));
          Navigator.pop(sheetContext);
        },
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
  List<FoodNutritionItem> _results = InMemoryNutritionRepository.catalog;

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  void _onSearch(String query) {
    final clean = query.trim().toLowerCase();
    setState(() {
      if (clean.isEmpty) {
        _results = InMemoryNutritionRepository.catalog;
      } else {
        _results = InMemoryNutritionRepository.catalog
            .where(
              (f) =>
                  f.name.toLowerCase().contains(clean) ||
                  f.category.toLowerCase().contains(clean),
            )
            .toList(growable: false);
      }
    });
  }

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
                child: _results.isEmpty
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
                        itemCount: _results.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, index) {
                          final ref = _results[index];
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
                                  amount: ref.defaultAmount.toStringAsFixed(0),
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
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
