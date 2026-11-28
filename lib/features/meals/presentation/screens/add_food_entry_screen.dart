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
import '../../../nutrition/data/repositories/in_memory_nutrition_repository.dart';
import '../../../nutrition/domain/entities/food_nutrition_item.dart';
import '../../../nutrition/domain/repositories/nutrition_repository.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';
import '../../domain/entities/logged_meal.dart';
import '../../domain/entities/meal_draft.dart';
import '../../domain/entities/meal_food_item.dart';
import '../../domain/entities/meal_nutrition.dart';
import '../bloc/meals_bloc.dart';
import '../widgets/meal_saved_sheet.dart';

/// Full-screen food finder and portion editor matching Figma
/// `NutriVision · Add or edit food entry` (`185:3790`).
class AddFoodEntryScreen extends StatefulWidget {
  const AddFoodEntryScreen({
    super.key,
    this.mode = 'log',
    this.initialCategory,
    this.dateIso,
  });

  /// `'log'` logs directly as a consumed diary entry; `'draft'` appends to
  /// the active [MealsBloc] meal review draft.
  final String mode;
  final String? initialCategory;
  final String? dateIso;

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

  Future<void> _toggleFavorite(String foodId) async {
    final updated = await _nutritionRepo.toggleFavoriteFood(foodId);
    if (!mounted) return;
    setState(() => _favoriteIds = updated);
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

  void _openCustomFoodDialog() {
    final nameCtrl = TextEditingController(text: _searchCtrl.text.trim());
    final calCtrl = TextEditingController(text: '180');
    final protCtrl = TextEditingController(text: '10');
    final carbsCtrl = TextEditingController(text: '20');
    final fatCtrl = TextEditingController(text: '6');

    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.cream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text(
          'Add custom food (per 100g)',
          style: TextStyle(
            color: AppColors.darkGreen,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Food name'),
              ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: calCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'kcal'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: protCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Protein g'),
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: carbsCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Carbs g'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: fatCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Fat g'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.green),
            onPressed: () {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              final custom = FoodNutritionItem(
                id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
                name: name,
                category: 'Custom',
                caloriesPer100g: double.tryParse(calCtrl.text.trim()) ?? 180,
                proteinPer100g: double.tryParse(protCtrl.text.trim()) ?? 10,
                carbsPer100g: double.tryParse(carbsCtrl.text.trim()) ?? 20,
                fatPer100g: double.tryParse(fatCtrl.text.trim()) ?? 6,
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
      ),
    );
  }

  Future<void> _saveEntry() async {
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

    MealsBloc? mealsBloc;
    try {
      mealsBloc = context.read<MealsBloc>();
    } catch (_) {
      mealsBloc = null;
    }

    if (widget.mode == 'draft') {
      mealsBloc?.add(MealDraftFoodAdded(foodItem));
      AppToast.show(
        context,
        message: 'Added "${foodItem.name}" to your meal.',
        type: AppToastType.success,
      );
      if (context.canPop()) context.pop();
      return;
    }

    final nutrition = MealNutrition.fromItems([foodItem]);
    final isToday =
        _selectedDateTime.year == DateTime.now().year &&
        _selectedDateTime.month == DateTime.now().month &&
        _selectedDateTime.day == DateTime.now().day;
    final dayLabel = isToday
        ? 'Today'
        : DateFormat('EEE, MMM d').format(_selectedDateTime);
    final timeStr = DateFormat('h:mm a').format(_selectedDateTime);

    final meal = LoggedMeal(
      id: 'manual_${_selectedDateTime.microsecondsSinceEpoch}',
      name: foodItem.name,
      category: _selectedCategory,
      timeLabel: '$dayLabel · $timeStr',
      servingLabel: '${foodItem.amount} ${foodItem.unit} · Added manually',
      imageUrl: '',
      nutrition: nutrition,
      foods: [foodItem],
      loggedAt: _selectedDateTime,
    );

    mealsBloc?.add(MealSaveRequested(meal));
    await showMealSavedConfirmation(context, savedMeal: meal);
  }

  @override
  Widget build(BuildContext context) {
    final userAllergies = _userAllergies(context);
    final displayed = _showFavoritesOnly
        ? _foods.where((f) => _favoriteIds.contains(f.id)).toList()
        : _foods;

    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    final preview = _selectedFood?.calculateFor(amount, _selectedUnit);
    final matchedAllergens = _selectedFood == null
        ? const <String>[]
        : _selectedFood!.allergens
              .where(
                (a) => userAllergies.any(
                  (ua) => ua.toLowerCase() == a.toLowerCase(),
                ),
              )
              .toList();

    final topInset = MediaQuery.paddingOf(context).top;
    const headerBaseHeight = 148.0;
    final headerHeight = AppOverlayScaffold.contentTop(
      context,
      headerBaseHeight,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: AppOverlayScaffold(
        header: Container(
          width: double.infinity,
          height: topInset + AppResponsive.value(context, headerBaseHeight),
          padding: EdgeInsets.fromLTRB(
            AppResponsive.value(context, 20),
            topInset + AppResponsive.value(context, 8),
            AppResponsive.value(context, 20),
            AppResponsive.value(context, 16),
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
                        Icons.arrow_back_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        widget.mode == 'draft' ? 'Back' : 'Home',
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
              SizedBox(height: AppResponsive.value(context, 8)),
              Text(
                widget.mode == 'draft' ? 'Add food to meal' : 'Your food entry',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: AppResponsive.font(context, 26),
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                ),
              ),
              SizedBox(height: AppResponsive.value(context, 4)),
              Text(
                'Add or edit food · Not saved yet',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.softGreen,
                  fontSize: AppResponsive.font(context, 12.5),
                ),
              ),
            ],
          ),
        ),
        body: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            AppResponsive.value(context, 20),
            headerHeight + AppResponsive.value(context, 16),
            AppResponsive.value(context, 20),
            AppResponsive.value(context, 32),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Find your food',
                style: TextStyle(
                  color: AppColors.darkGreen,
                  fontSize: AppResponsive.font(context, 17),
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: AppResponsive.value(context, 10)),
              // Search field
              TextField(
                controller: _searchCtrl,
                onChanged: _loadFoods,
                decoration: InputDecoration(
                  hintText: 'Search chicken, oats, yogurt, avocado...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            _loadFoods('');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(100),
                    borderSide: const BorderSide(color: AppColors.borderGreen),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(100),
                    borderSide: BorderSide(
                      color: AppColors.borderGreen.withValues(alpha: 0.7),
                    ),
                  ),
                ),
              ),
              SizedBox(height: AppResponsive.value(context, 10)),
              // Meals / Favorites pill switcher matching Figma
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.softGreen,
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _SourceTab(
                        label: 'Meals',
                        selected: !_showFavoritesOnly,
                        onTap: () => setState(() => _showFavoritesOnly = false),
                      ),
                    ),
                    Expanded(
                      child: _SourceTab(
                        label: _favoriteIds.isNotEmpty
                            ? 'Favorites (${_favoriteIds.length})'
                            : 'Favorites',
                        selected: _showFavoritesOnly,
                        onTap: () => setState(() => _showFavoritesOnly = true),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: AppResponsive.value(context, 8)),
              Text(
                'Food database · Estimates per 100 g',
                style: TextStyle(
                  color: AppColors.mutedGreen,
                  fontSize: AppResponsive.font(context, 11.5),
                ),
              ),
              SizedBox(height: AppResponsive.value(context, 10)),
              // Results list
              if (displayed.isEmpty)
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(AppResponsive.value(context, 18)),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.softGreen),
                  ),
                  child: Column(
                    children: [
                      Text(
                        _showFavoritesOnly
                            ? 'No favorite foods starred yet'
                            : 'No matching foods in catalog',
                        style: TextStyle(
                          color: AppColors.darkGreen,
                          fontSize: AppResponsive.font(context, 14),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: AppResponsive.value(context, 8)),
                      OutlinedButton.icon(
                        onPressed: _openCustomFoodDialog,
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Add custom food'),
                      ),
                    ],
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 240),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: displayed.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, index) {
                      final item = displayed[index];
                      final isSelected = _selectedFood?.id == item.id;
                      final isFav = _favoriteIds.contains(item.id);
                      final baseline = item.calculateFor(
                        item.defaultAmount,
                        item.defaultUnit,
                      );
                      return InkWell(
                        onTap: () => setState(() => _selectFood(item)),
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: AppResponsive.value(context, 14),
                            vertical: AppResponsive.value(context, 10),
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.softGreen
                                : Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.green
                                  : AppColors.softGreen,
                              width: isSelected ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.name,
                                      style: TextStyle(
                                        color: AppColors.darkGreen,
                                        fontSize: AppResponsive.font(
                                          context,
                                          14,
                                        ),
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      '${item.defaultAmount.toStringAsFixed(0)} ${item.defaultUnit} · '
                                      '${baseline.calories} kcal · ${baseline.protein.round()}g P',
                                      style: TextStyle(
                                        color: AppColors.mutedGreen,
                                        fontSize: AppResponsive.font(
                                          context,
                                          11.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  isFav
                                      ? Icons.star_rounded
                                      : Icons.star_border_rounded,
                                  color: isFav
                                      ? const Color(0xFFD19A00)
                                      : AppColors.mutedGreen,
                                ),
                                onPressed: () => _toggleFavorite(item.id),
                              ),
                              Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.green
                                      : Colors.transparent,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.green
                                        : AppColors.borderGreen,
                                  ),
                                ),
                                child: Icon(
                                  isSelected
                                      ? Icons.check_rounded
                                      : Icons.add_rounded,
                                  size: 16,
                                  color: isSelected
                                      ? Colors.white
                                      : AppColors.mutedGreen,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _openCustomFoodDialog,
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 17),
                  label: const Text('Create custom food'),
                ),
              ),
              if (_selectedFood != null) ...[
                SizedBox(height: AppResponsive.value(context, 8)),
                // Portion + live macro card
                Container(
                  padding: EdgeInsets.all(AppResponsive.value(context, 16)),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.softGreen),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Portion for ${_selectedFood!.name}',
                        style: TextStyle(
                          color: AppColors.darkGreen,
                          fontSize: AppResponsive.font(context, 14.5),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: AppResponsive.value(context, 10)),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: _amountCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                labelText: 'Amount',
                                filled: true,
                                fillColor: AppColors.cream,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: DropdownButtonFormField<String>(
                              initialValue: _selectedUnit,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: 'Unit',
                                filled: true,
                                fillColor: AppColors.cream,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              items: _units
                                  .map(
                                    (u) => DropdownMenuItem(
                                      value: u,
                                      child: Text(u),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedUnit = val);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      if (preview != null) ...[
                        SizedBox(height: AppResponsive.value(context, 12)),
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(
                            AppResponsive.value(context, 12),
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.softGreen,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  '${preview.calories} kcal',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: AppColors.darkGreen,
                                    fontSize: AppResponsive.font(context, 17),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              SizedBox(width: AppResponsive.value(context, 8)),
                              Flexible(
                                child: Text(
                                  'P ${preview.protein.round()}g · C ${preview.carbs.round()}g · F ${preview.fat.round()}g',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    color: AppColors.darkGreen,
                                    fontSize: AppResponsive.font(context, 12),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (matchedAllergens.isNotEmpty) ...[
                        SizedBox(height: AppResponsive.value(context, 10)),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.peach,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.warning_amber_rounded,
                                color: AppColors.darkGreen,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Allergen alert: matches ${matchedAllergens.join(', ')} in your profile.',
                                  style: const TextStyle(
                                    color: AppColors.darkGreen,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              if (widget.mode != 'draft') ...[
                SizedBox(height: AppResponsive.value(context, 14)),
                Text(
                  DateFormat('EEEE, MMM d').format(_selectedDateTime),
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 14),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: AppResponsive.value(context, 8)),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedCategory,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Meal',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        items: _occasions
                            .map(
                              (c) => DropdownMenuItem(value: c, child: Text(c)),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _selectedCategory = val);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        onTap: _pickTime,
                        borderRadius: BorderRadius.circular(14),
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: 'Time eaten',
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                DateFormat('h:mm a').format(_selectedDateTime),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 18,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              SizedBox(height: AppResponsive.value(context, 20)),
              SizedBox(
                width: double.infinity,
                height: AppResponsive.value(context, 52),
                child: ElevatedButton(
                  onPressed: _saveEntry,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.green,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: EdgeInsets.symmetric(
                      horizontal: AppResponsive.value(context, 18),
                    ),
                    shape: const StadiumBorder(),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.mode == 'draft'
                              ? 'Add to meal review'
                              : 'Save entry to diary',
                          style: TextStyle(
                            fontSize: AppResponsive.font(context, 15),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Container(
                        width: AppResponsive.value(context, 32),
                        height: AppResponsive.value(context, 32),
                        decoration: const BoxDecoration(
                          color: AppColors.lime,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.north_east_rounded,
                          color: AppColors.darkGreen,
                          size: 18,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: AppResponsive.value(context, 8)),
              Center(
                child: Text(
                  widget.mode == 'draft'
                      ? 'Macros recalculate automatically inside your meal review.'
                      : 'Saved entries update Diary, Home and Progress.',
                  style: TextStyle(
                    color: AppColors.mutedGreen,
                    fontSize: AppResponsive.font(context, 11.5),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SourceTab extends StatelessWidget {
  const _SourceTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.green : Colors.transparent,
          borderRadius: BorderRadius.circular(100),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppColors.darkGreen,
            fontSize: AppResponsive.font(context, 12.5),
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
