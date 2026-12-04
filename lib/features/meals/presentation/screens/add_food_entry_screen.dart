import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/utils/allergens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../nutrition/domain/entities/food_nutrition_item.dart';
import '../../../nutrition/presentation/bloc/food_catalog_bloc.dart';
import '../../../nutrition/presentation/cubit/food_check_cubit.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';
import '../../domain/entities/logged_meal.dart';
import '../../domain/entities/meal_food_item.dart';
import '../bloc/meals_bloc.dart';
import '../widgets/add_food_entry_widgets.dart';
import '../widgets/meal_saved_sheet.dart';
import '../../../../core/widgets/app_primary_pill_button.dart';
import '../../../../core/widgets/app_flow_header.dart';
import 'food_search_results_screen.dart';
import '../../domain/services/meal_slot_resolver.dart';

/// Food finder and portion editor (Figma "Add Manually", 206:7112).
class AddFoodEntryScreen extends StatefulWidget {
  const AddFoodEntryScreen({super.key, this.initialCategory, this.dateIso});

  final String? initialCategory;
  final String? dateIso;

  /// Header height below the status bar at the 390 reference width (the
  /// 184 Figma flow header, like Meal Details).
  static const double headerHeight = 140;

  /// Results shown inline; "Show all N results" opens the rest on the
  /// separate results screen.
  static const int collapsedResultCount = 3;

  @override
  State<AddFoodEntryScreen> createState() => _AddFoodEntryScreenState();
}

class _AddFoodEntryScreenState extends State<AddFoodEntryScreen> {
  static const _occasions = ['Breakfast', 'Lunch', 'Dinner', 'Snack'];
  static const _units = [
    'g',
    'ml',
    'serving',
    'bowl',
    'cup',
    'piece',
    'slice',
    'tbsp',
    'tsp',
  ];

  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController(text: '120');

  /// Foods created with "Create custom food", shown before the results
  /// until the next search.
  List<FoodNutritionItem> _customFoods = const [];
  FoodNutritionItem? _selectedFood;
  AddFoodSource _source = AddFoodSource.meals;
  bool get _showFavoritesOnly => _source == AddFoodSource.favorites;
  bool get _showEatenBefore => _source == AddFoodSource.eatenBefore;
  late String _selectedCategory;
  late DateTime _selectedDateTime;
  String _selectedUnit = 'g';

  /// Meals state when Confirm was tapped; non-null while that save runs.
  MealsState? _stateAtConfirmStart;
  StreamSubscription<MealsState>? _confirmSub;

  /// Meals already logged, for the meal-order guess of the slot.
  List<LoggedMeal> _eatenMeals() {
    try {
      return context.read<MealsBloc>().state.meals;
    } catch (_) {
      return const [];
    }
  }

  @override
  void initState() {
    super.initState();
    final parsedDate = widget.dateIso != null
        ? DateTime.tryParse(widget.dateIso!)
        : null;
    final now = DateTime.now();
    _selectedDateTime = parsedDate != null
        ? DateTime(
            parsedDate.year,
            parsedDate.month,
            parsedDate.day,
            now.hour,
            now.minute,
          )
        : now;
    _selectedCategory = _occasions.contains(widget.initialCategory)
        ? widget.initialCategory!
        : MealSlotResolver.nextSlot(_eatenMeals(), _selectedDateTime);
    context.read<FoodCatalogBloc>().add(const FoodCatalogStarted());
  }

  @override
  void dispose() {
    _confirmSub?.cancel();
    _searchCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  MealsBloc? _maybeMealsBloc() {
    try {
      return context.read<MealsBloc>();
    } catch (_) {
      return null;
    }
  }

  void _search([String query = '']) {
    if (_customFoods.isNotEmpty) setState(() => _customFoods = const []);
    // Typing searches the food database.
    if (_showEatenBefore) setState(() => _source = AddFoodSource.meals);
    context.read<FoodCatalogBloc>().add(FoodCatalogSearched(query));
  }

  /// The first result is selected once results arrive, until the user picks
  /// a food.
  void _onCatalogChanged(BuildContext context, FoodCatalogState state) {
    if (_selectedFood == null && state.foods.isNotEmpty) {
      setState(() => _selectFood(state.foods.first));
    }
  }

  void _selectFood(FoodNutritionItem item) {
    _selectedFood = item;
    _amountCtrl.text = item.defaultAmount.toStringAsFixed(
      item.defaultAmount.truncateToDouble() == item.defaultAmount ? 0 : 1,
    );
    _selectedUnit = _units.contains(item.defaultUnit) ? item.defaultUnit : 'g';
  }

  /// Stars or unstars [foodId] and completes with the updated favorites (the
  /// full results screen shows them too).
  Future<Set<String>> _toggleFavorite(String foodId) async {
    final bloc = context.read<FoodCatalogBloc>();
    final wasFavorite = bloc.state.favoriteIds.contains(foodId);
    bloc.add(FoodFavoriteToggled(foodId));
    final updated = await bloc.stream
        .firstWhere((s) => s.favoriteIds.contains(foodId) != wasFavorite)
        .timeout(const Duration(seconds: 5), onTimeout: () => bloc.state);
    return updated.favoriteIds;
  }

  /// Opens every result on its own screen; a food picked there becomes the
  /// selected food here.
  Future<void> _openAllResults(List<FoodNutritionItem> results) async {
    final router = GoRouter.maybeOf(context);
    if (router == null) return;
    final picked = await router.pushNamed<FoodNutritionItem>(
      'food-search-results',
      extra: FoodSearchResultsArgs(
        results: List.unmodifiable(results),
        favoriteIds: context.read<FoodCatalogBloc>().state.favoriteIds,
        onToggleFavorite: _toggleFavorite,
        query: _searchCtrl.text,
        selectedId: _selectedFood?.id,
        favoritesOnly: _showFavoritesOnly,
      ),
    );
    if (picked != null && mounted) setState(() => _selectFood(picked));
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDateTime),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedDateTime = DateTime(
        _selectedDateTime.year,
        _selectedDateTime.month,
        _selectedDateTime.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Set<String> _userAllergies(BuildContext context) {
    try {
      return BlocProvider.of<OnboardingBloc>(
        context,
        listen: true,
      ).state.profile.activeAllergies;
    } catch (_) {
      return const {};
    }
  }

  void _leave() {
    final router = GoRouter.maybeOf(context);
    if (router == null) {
      Navigator.maybePop(context);
    } else if (router.canPop()) {
      router.pop();
    } else {
      router.go('/home');
    }
  }

  void _openCustomFoodDialog() {
    final nameCtrl = TextEditingController(text: _searchCtrl.text.trim());
    final calCtrl = TextEditingController(text: '180');
    final protCtrl = TextEditingController(text: '10');
    final carbsCtrl = TextEditingController(text: '20');
    final fatCtrl = TextEditingController(text: '6');
    String? nameError;
    String? valuesError;
    var checking = false;
    final foodCheck = FoodCheckCubit.maybeOf(context);

    double? parse(TextEditingController ctrl) {
      final value = double.tryParse(ctrl.text.trim());
      return value == null || value < 0 ? null : value;
    }

    String show(double value) {
      final rounded = (value * 10).round() / 10;
      return rounded == rounded.roundToDouble()
          ? rounded.toInt().toString()
          : rounded.toString();
    }

    // Corrects the name and fills the values per 100 g with the AI (only
    // the name is sent); the user can still change every value.
    Future<void> fillInWithAi(
      BuildContext dialogCtx,
      StateSetter setDialogState,
    ) async {
      final name = nameCtrl.text.trim();
      if (name.isEmpty) {
        setDialogState(() => nameError = 'Enter a food name');
        return;
      }
      setDialogState(() {
        checking = true;
        nameError = null;
        valuesError = null;
      });
      final result = await foodCheck!.check(name);
      // The dialog may have been closed while the AI answered.
      if (!dialogCtx.mounted) return;
      setDialogState(() {
        checking = false;
        final food = result.food;
        if (!result.isFood) {
          nameError = result.notFoodMessage;
        } else if (food != null) {
          nameCtrl.text = result.name;
          calCtrl.text = show(food.caloriesPer100g);
          protCtrl.text = show(food.proteinPer100g);
          carbsCtrl.text = show(food.carbsPer100g);
          fatCtrl.text = show(food.fatPer100g);
        } else {
          valuesError = result.outcome == FoodCheckOutcome.quota
              ? 'The AI usage limit is reached for now. Enter the values '
                    'yourself.'
              : 'Couldn’t estimate “$name” right now. Enter '
                    'the values yourself.';
        }
      });
    }

    showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          Widget field(
            String label,
            TextEditingController ctrl, {
            bool number = true,
            String? error,
          }) => TextField(
            controller: ctrl,
            keyboardType: number
                ? const TextInputType.numberWithOptions(decimal: true)
                : TextInputType.text,
            textCapitalization: number
                ? TextCapitalization.none
                : TextCapitalization.sentences,
            style: const TextStyle(color: AppColors.darkGreen),
            decoration: addFoodDialogInputDecoration(label, errorText: error),
          );

          return AlertDialog(
            backgroundColor: AppColors.cream,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
            title: const Text(
              'Create custom food',
              style: TextStyle(
                color: AppColors.darkGreen,
                fontWeight: FontWeight.w800,
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AddFoodCaption('Values per 100 g'),
                  const SizedBox(height: 12),
                  field('Food name', nameCtrl, number: false, error: nameError),
                  if (foodCheck != null && foodCheck.canCheck)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed: checking
                            ? null
                            : () => fillInWithAi(dialogCtx, setDialogState),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.green,
                        ),
                        icon: checking
                            ? const SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.green,
                                ),
                              )
                            : const Icon(Icons.auto_awesome_rounded, size: 18),
                        label: Text(
                          checking ? 'Checking food…' : 'Fill in with AI',
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: field('kcal', calCtrl)),
                      const SizedBox(width: 10),
                      Expanded(child: field('Protein g', protCtrl)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: field('Carbs g', carbsCtrl)),
                      const SizedBox(width: 10),
                      Expanded(child: field('Fat g', fatCtrl)),
                    ],
                  ),
                  if (valuesError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      valuesError!,
                      style: TextStyle(
                        color: Theme.of(dialogCtx).colorScheme.error,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.darkGreen,
                ),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.green,
                  foregroundColor: AppColors.cream,
                ),
                onPressed: () {
                  final name = nameCtrl.text.trim();
                  final kcal = parse(calCtrl);
                  final protein = parse(protCtrl);
                  final carbs = parse(carbsCtrl);
                  final fat = parse(fatCtrl);
                  final valuesOk = [
                    kcal,
                    protein,
                    carbs,
                    fat,
                  ].every((v) => v != null);
                  if (name.isEmpty || !valuesOk) {
                    setDialogState(() {
                      nameError = name.isEmpty ? 'Enter a food name' : null;
                      valuesError = valuesOk
                          ? null
                          : 'Enter numbers of 0 or more for every value.';
                    });
                    return;
                  }
                  final custom = FoodNutritionItem(
                    id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
                    name: name,
                    category: 'Custom',
                    caloriesPer100g: kcal!,
                    proteinPer100g: protein!,
                    carbsPer100g: carbs!,
                    fatPer100g: fat!,
                  );
                  setState(() {
                    _selectFood(custom);
                    _customFoods = [custom, ..._customFoods];
                  });
                  Navigator.of(dialogCtx).pop();
                },
                child: const Text('Use food'),
              ),
            ],
          );
        },
      ),
    );
  }

  /// The selected food at the entered portion, or null (with a toast)
  /// when no food is selected or the amount is not valid.
  MealFoodItem? _entryFoodItem() {
    final food = _selectedFood;
    if (food == null) {
      AppToast.show(
        context,
        message: 'Select or create a food item first.',
        type: AppToastType.warning,
      );
      return null;
    }

    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (amount <= 0) {
      AppToast.show(
        context,
        message: 'Enter a valid amount greater than 0.',
        type: AppToastType.warning,
      );
      return null;
    }

    return MealFoodItem(
      name: food.name,
      amount: amount.toStringAsFixed(
        amount.truncateToDouble() == amount ? 0 : 1,
      ),
      unit: _selectedUnit,
      caloriesPer100g: food.caloriesPer100g,
      proteinPer100g: food.proteinPer100g,
      carbsPer100g: food.carbsPer100g,
      fatPer100g: food.fatPer100g,
      gramsPerServing: food.gramsPerServing,
      gramsPerPiece: food.gramsPerPiece,
      allergens: food.allergens,
    );
  }

  /// "Edit entry": starts a manual draft with the food and opens Make it
  /// your meal, where more foods can be added before saving.
  void _saveEntry() {
    final foodItem = _entryFoodItem();
    if (foodItem == null) return;
    final mealsBloc = _maybeMealsBloc();

    // Figma flow: Add Manually → "Edit entry" → Make it your meal → Meal
    // details → Confirm & save. The selected food starts a manual draft.
    if (mealsBloc == null) {
      AppToast.show(
        context,
        message: 'Meal review is unavailable right now.',
        type: AppToastType.info,
      );
      return;
    }
    mealsBloc
      ..add(
        MealManualDraftStarted(
          category: _selectedCategory,
          loggedAt: _selectedDateTime,
        ),
      )
      ..add(MealDraftFoodAdded(foodItem));
    GoRouter.maybeOf(
      context,
    )?.pushNamed('meal-review', queryParameters: const {'mode': 'manual'});
  }

  /// "Confirm": saves the food straight to the diary as one meal, through
  /// the same draft save as Meal details (owner request, 2026-12-03).
  void _confirmEntry() {
    if (_stateAtConfirmStart != null) return;
    final foodItem = _entryFoodItem();
    if (foodItem == null) return;
    final mealsBloc = _maybeMealsBloc();
    if (mealsBloc == null) {
      AppToast.show(
        context,
        message: 'Saving is unavailable right now.',
        type: AppToastType.info,
      );
      return;
    }
    _watchSave(mealsBloc, failure: 'Couldn’t save this food. Try again.');
    mealsBloc
      ..add(
        MealManualDraftStarted(
          category: _selectedCategory,
          loggedAt: _selectedDateTime,
        ),
      )
      ..add(MealDraftFoodAdded(foodItem))
      ..add(const MealDraftConfirmed());
  }

  /// "Eaten before": logs [meal] again at the meal and time chosen below,
  /// with one tap (audit improvement, 2026-12-03).
  void _logAgain(LoggedMeal meal) {
    if (_stateAtConfirmStart != null) return;
    final mealsBloc = _maybeMealsBloc();
    if (mealsBloc == null) return;
    _watchSave(mealsBloc, failure: 'Couldn’t log this meal. Try again.');
    mealsBloc.add(
      MealLogAgainRequested(
        meal,
        category: _selectedCategory,
        loggedAt: _selectedDateTime,
      ),
    );
  }

  /// Follows the next save: shows "Meal saved to diary" on success and
  /// [failure] otherwise. Saving actions stay disabled meanwhile.
  void _watchSave(MealsBloc mealsBloc, {required String failure}) {
    final start = mealsBloc.state;
    setState(() => _stateAtConfirmStart = start);
    _confirmSub?.cancel();
    _confirmSub = mealsBloc.stream.listen((state) {
      if (!mounted) return;
      if (state.saveCounter > start.saveCounter) {
        _endConfirm();
        final saved = state.lastSavedMeal;
        if (saved != null && (ModalRoute.of(context)?.isCurrent ?? true)) {
          showMealSavedConfirmation(context, savedMeal: saved);
        }
      } else if (state.status == MealsStatus.failure) {
        _endConfirm();
        AppToast.show(context, message: failure, type: AppToastType.error);
      }
    });
  }

  /// Meals logged before, each name once, newest first.
  static List<LoggedMeal> _eatenBefore(List<LoggedMeal> meals) {
    final sorted = [...meals]
      ..sort((a, b) => b.effectiveLoggedAt.compareTo(a.effectiveLoggedAt));
    final seen = <String>{};
    return [
      for (final meal in sorted)
        if (seen.add(meal.name.trim().toLowerCase())) meal,
    ].take(_eatenBeforeLimit).toList();
  }

  static const _eatenBeforeLimit = 10;

  void _endConfirm() {
    _confirmSub?.cancel();
    _confirmSub = null;
    setState(() => _stateAtConfirmStart = null);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: BlocConsumer<FoodCatalogBloc, FoodCatalogState>(
        listenWhen: (previous, current) => previous.foods != current.foods,
        listener: _onCatalogChanged,
        builder: (context, catalog) => AppOverlayScaffold(
          header: AppFlowHeader(
            title: 'Your food entry',
            subtitle: 'Add or edit food · Not saved yet',
            backLabel: 'Home',
            bodyHeight: AddFoodEntryScreen.headerHeight,
            onBack: _leave,
          ),
          body: _buildBody(context, catalog),
        ),
      ),
    );
  }

  /// Inline results: the first few (with the selected food kept visible),
  /// then "Show all N results" and, in Meals only, "Create custom food".
  Widget _buildEatenBefore() {
    final mealsBloc = _maybeMealsBloc();
    if (mealsBloc == null) return const SizedBox.shrink();
    return BlocBuilder<MealsBloc, MealsState>(
      bloc: mealsBloc,
      buildWhen: (previous, current) => previous.meals != current.meals,
      builder: (context, state) => AddFoodEatenBeforeList(
        meals: _eatenBefore(state.meals),
        onLogAgain: _stateAtConfirmStart == null ? _logAgain : null,
      ),
    );
  }

  List<Widget> _buildResults(
    BuildContext context,
    List<FoodNutritionItem> displayed,
    FoodNutritionItem? selected,
    Set<String> favoriteIds,
  ) {
    double v(double base) => AppResponsive.value(context, base);
    final customFood = AddFoodCustomFoodButton(
      onPressed: _openCustomFoodDialog,
    );

    if (displayed.isEmpty) {
      return [
        if (_showFavoritesOnly)
          const AddFoodEmptyResults(
            message: 'No favorite foods yet',
            hint: 'Tap the star on a food in Meals to keep it here.',
          )
        else
          AddFoodEmptyResults(
            message: 'No matching foods in catalog',
            hint: 'Check the spelling or create your own food.',
            action: customFood,
          ),
      ];
    }

    const limit = AddFoodEntryScreen.collapsedResultCount;
    final visible = displayed.take(limit).toList();
    // A food picked on the full results screen stays visible here.
    if (selected != null &&
        !visible.any((f) => f.id == selected.id) &&
        displayed.any((f) => f.id == selected.id)) {
      visible
        ..removeLast()
        ..insert(0, selected);
    }
    final hasMore = displayed.length > limit;

    return [
      for (var i = 0; i < visible.length; i++) ...[
        if (i > 0) SizedBox(height: v(12)),
        AddFoodResultRow(
          item: visible[i],
          selected: selected?.id == visible[i].id,
          favorite: favoriteIds.contains(visible[i].id),
          onSelect: () => setState(() => _selectFood(visible[i])),
          onToggleFavorite: () => _toggleFavorite(visible[i].id),
        ),
      ],
      if (hasMore || !_showFavoritesOnly) ...[
        SizedBox(height: v(6)),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: v(16),
          runSpacing: v(2),
          children: [
            if (hasMore)
              AddFoodShowAllLink(
                count: displayed.length,
                onPressed: () => _openAllResults(displayed),
              ),
            if (!_showFavoritesOnly) customFood,
          ],
        ),
      ],
    ];
  }

  Widget _buildBody(BuildContext context, FoodCatalogState catalog) {
    double v(double base) => AppResponsive.value(context, base);
    final userAllergies = _userAllergies(context);
    final favoriteIds = catalog.favoriteIds;
    final foods = [..._customFoods, ...catalog.foods];
    final displayed = _showFavoritesOnly
        ? foods.where((f) => favoriteIds.contains(f.id)).toList()
        : foods;
    final selected = _selectedFood;
    final matchedAllergens = selected == null
        ? const <String>[]
        : Allergens.matchingIn(selected.allergens, [
            selected.name,
          ], userAllergies).toList();

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        v(20),
        AppOverlayScaffold.contentTop(
              context,
              AddFoodEntryScreen.headerHeight,
            ) +
            v(22),
        v(20),
        MediaQuery.paddingOf(context).bottom + v(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AddFoodSectionTitle('Find your food'),
          SizedBox(height: v(10)),
          AddFoodSearchField(
            controller: _searchCtrl,
            onChanged: _search,
            onClear: () {
              _searchCtrl.clear();
              _search();
            },
          ),
          SizedBox(height: v(13)),
          AddFoodSourceTabs(
            source: _source,
            onChanged: (source) => setState(() => _source = source),
          ),
          SizedBox(height: v(10)),
          AddFoodCaption(switch (_source) {
            AddFoodSource.meals => 'Food database · Estimates per 100 g',
            AddFoodSource.favorites =>
              'Your starred foods · Estimates per 100 g',
            AddFoodSource.eatenBefore =>
              'Tap + to log a meal again at the meal and time below',
          }),
          SizedBox(height: v(12)),
          if (_showEatenBefore)
            _buildEatenBefore()
          else
            ..._buildResults(context, displayed, selected, favoriteIds),
          if (selected != null && !_showEatenBefore) ...[
            SizedBox(height: v(12)),
            AddFoodPortionCard(
              food: selected,
              amountController: _amountCtrl,
              onAmountChanged: (_) => setState(() {}),
              unit: _selectedUnit,
              units: _units,
              onUnitChanged: (unit) => setState(() => _selectedUnit = unit),
              matchedAllergens: matchedAllergens,
            ),
          ],
          SizedBox(height: v(25)),
          Text(
            DateFormat('EEEE, MMM d').format(_selectedDateTime),
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 15),
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: v(20)),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: AddFoodSelectField(
                  label: 'Meal',
                  value: _selectedCategory,
                  options: _occasions,
                  onChanged: (category) =>
                      setState(() => _selectedCategory = category),
                ),
              ),
              SizedBox(width: v(12)),
              Expanded(
                child: AddFoodTapField(
                  label: 'Time eaten',
                  value: DateFormat('h:mm a').format(_selectedDateTime),
                  onTap: _pickTime,
                ),
              ),
            ],
          ),
          SizedBox(height: v(25)),
          Row(
            children: [
              Expanded(
                child: AddFoodSecondaryButton(
                  label: 'Edit entry',
                  onPressed: _saveEntry,
                ),
              ),
              SizedBox(width: v(10)),
              Expanded(
                child: AppPrimaryPillButton(
                  label: 'Confirm',
                  icon: Icons.check_rounded,
                  onPressed: _stateAtConfirmStart == null
                      ? _confirmEntry
                      : null,
                ),
              ),
            ],
          ),
          SizedBox(height: v(14)),
          const AddFoodCaption(
            'Saved entries update Diary, Home and Progress.',
          ),
        ],
      ),
    );
  }
}
