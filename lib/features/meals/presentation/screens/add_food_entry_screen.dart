import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
// Deferred violation #1 (agents/skills/architecture-audit-refactor.md): this
// screen reads NutritionRepository directly. Kept until the owner approves a
// repair; do not copy this pattern.
import '../../../nutrition/data/repositories/in_memory_nutrition_repository.dart';
import '../../../nutrition/domain/entities/food_nutrition_item.dart';
import '../../../nutrition/domain/repositories/nutrition_repository.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';
import '../../domain/entities/meal_draft.dart';
import '../../domain/entities/meal_food_item.dart';
import '../bloc/meals_bloc.dart';
import '../widgets/add_food_entry_widgets.dart';
import '../../../../core/widgets/app_primary_pill_button.dart';
import '../../../../core/widgets/app_flow_header.dart';
import 'food_search_results_screen.dart';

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

  late NutritionRepository _nutritionRepo;
  List<FoodNutritionItem> _foods = const [];
  Set<String> _favoriteIds = const {};
  FoodNutritionItem? _selectedFood;
  bool _showFavoritesOnly = false;
  late String _selectedCategory;
  late DateTime _selectedDateTime;
  String _selectedUnit = 'g';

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
        : MealDraft.inferCategoryForTime(_selectedDateTime);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    try {
      _nutritionRepo = context.read<NutritionRepository>();
    } catch (_) {
      _nutritionRepo = InMemoryNutritionRepository();
    }
    _loadFoods();
  }

  @override
  void dispose() {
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

  Future<void> _loadFoods([String query = '']) async {
    final results = await _nutritionRepo.searchFoods(query);
    final favs = await _nutritionRepo.getFavoriteFoodIds();
    if (!mounted) return;
    setState(() {
      _foods = results;
      _favoriteIds = favs;
      if (_selectedFood == null && results.isNotEmpty) {
        _selectFood(results.first);
      }
    });
  }

  void _selectFood(FoodNutritionItem item) {
    _selectedFood = item;
    _amountCtrl.text = item.defaultAmount.toStringAsFixed(
      item.defaultAmount.truncateToDouble() == item.defaultAmount ? 0 : 1,
    );
    _selectedUnit = _units.contains(item.defaultUnit) ? item.defaultUnit : 'g';
  }

  Future<Set<String>> _toggleFavorite(String foodId) async {
    final updated = await _nutritionRepo.toggleFavoriteFood(foodId);
    if (mounted) setState(() => _favoriteIds = updated);
    return updated;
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
        favoriteIds: _favoriteIds,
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

    double? parse(TextEditingController ctrl) {
      final value = double.tryParse(ctrl.text.trim());
      return value == null || value < 0 ? null : value;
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
                    _foods = [custom, ..._foods];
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

  void _saveEntry() {
    final food = _selectedFood;
    if (food == null) {
      AppToast.show(
        context,
        message: 'Select or create a food item first.',
        type: AppToastType.warning,
      );
      return;
    }

    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (amount <= 0) {
      AppToast.show(
        context,
        message: 'Enter a valid amount greater than 0.',
        type: AppToastType.warning,
      );
      return;
    }

    final foodItem = MealFoodItem(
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

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: AppOverlayScaffold(
        header: AppFlowHeader(
          title: 'Your food entry',
          subtitle: 'Add or edit food · Not saved yet',
          backLabel: 'Home',
          bodyHeight: AddFoodEntryScreen.headerHeight,
          onBack: _leave,
        ),
        body: _buildBody(context),
      ),
    );
  }

  /// Inline results: the first few (with the selected food kept visible),
  /// then "Show all N results" and, in Meals only, "Create custom food".
  List<Widget> _buildResults(
    BuildContext context,
    List<FoodNutritionItem> displayed,
    FoodNutritionItem? selected,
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
          favorite: _favoriteIds.contains(visible[i].id),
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

  Widget _buildBody(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final userAllergies = _userAllergies(context);
    final displayed = _showFavoritesOnly
        ? _foods.where((f) => _favoriteIds.contains(f.id)).toList()
        : _foods;
    final selected = _selectedFood;
    final matchedAllergens = selected == null
        ? const <String>[]
        : selected.allergens
              .where(
                (a) => userAllergies.any(
                  (ua) => ua.toLowerCase() == a.toLowerCase(),
                ),
              )
              .toList();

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
            onChanged: _loadFoods,
            onClear: () {
              _searchCtrl.clear();
              _loadFoods('');
            },
          ),
          SizedBox(height: v(13)),
          AddFoodSourceTabs(
            showFavorites: _showFavoritesOnly,
            onChanged: (favorites) =>
                setState(() => _showFavoritesOnly = favorites),
          ),
          SizedBox(height: v(10)),
          AddFoodCaption(
            _showFavoritesOnly
                ? 'Your starred foods · Estimates per 100 g'
                : 'Food database · Estimates per 100 g',
          ),
          SizedBox(height: v(12)),
          ..._buildResults(context, displayed, selected),
          if (selected != null) ...[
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
          AppPrimaryPillButton(
            label: 'Edit entry',
            icon: Icons.arrow_outward_rounded,
            onPressed: _saveEntry,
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
