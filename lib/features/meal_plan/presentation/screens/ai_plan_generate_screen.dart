import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_action_button.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/app_flow_header.dart';
import '../../../onboarding/domain/entities/onboarding_profile.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';
import '../../../profile/presentation/bloc/profile_bloc.dart';
import '../../domain/entities/daily_meal_plan.dart';
import '../../domain/entities/planned_meal.dart';
import '../bloc/meal_plan_bloc.dart';
import '../widgets/ai_plan_generate_widgets.dart';
import '../widgets/meal_plan_widgets.dart';
import '../widgets/planned_ai_recipe.dart';
import '../widgets/planned_meal_preview.dart';

/// AI Meal Plan Generator, Preview & Edit (Figma "AI Plan Generate",
/// 206:4892). Draft inputs are local to this screen; generating, editing and
/// approving the draft go through [MealPlanBloc].
class AiPlanGenerateScreen extends StatefulWidget {
  /// Shown when a plan came out without AI recipes (owner report,
  /// 2026-12-04: it was unclear why plans used saved recipes only).
  static const aiOffMessage =
      'Plan made from saved recipes. Turn on AI context in Privacy & Data '
      'to add AI recipes.';
  static const aiUnavailableMessage =
      'Plan made from saved recipes: AI recipes weren’t available this time.';

  const AiPlanGenerateScreen({super.key, this.initialDurationDays = 1});

  final int initialDurationDays;

  /// Header height below the status bar at the 390 reference width (the 207
  /// Figma screen header).
  static const double headerHeight = 160;

  @override
  State<AiPlanGenerateScreen> createState() => _AiPlanGenerateScreenState();
}

class _AiPlanGenerateScreenState extends State<AiPlanGenerateScreen> {
  static const _durations = [1, 3, 7];
  static const _goalOptions = [
    'Lose weight',
    'Maintain weight',
    'Build muscle',
    'Improve energy',
    'Eat healthier',
  ];

  /// Meals per day choices; the value is the repository meal pattern.
  static const List<AiPlanOption<String>> _mealPatterns = [
    (value: '3 meals + 1 snack', label: '4 · Breakfast, lunch, dinner + snack'),
    (value: '3 meals', label: '3 · Breakfast, lunch, dinner'),
    (value: '2 meals + 2 snacks', label: '4 · Breakfast, dinner + 2 snacks'),
  ];
  static const _fallbackFoods = ['Oats', 'Berries', 'Salmon'];

  final _draftKey = GlobalKey();
  late int _duration;
  String? _goal;
  String _mealPattern = _mealPatterns.first.value;
  final List<String> _foods = [];
  bool _seededFoods = false;
  bool _approving = false;

  /// First day of the plan; today until the user picks another date.
  DateTime _startDate = DateUtils.dateOnly(DateTime.now());

  @override
  void initState() {
    super.initState();
    _duration = _durations.contains(widget.initialDurationDays)
        ? widget.initialDurationDays
        : 1;
  }

  /// The saved profile, when an [OnboardingBloc] is provided above.
  OnboardingProfile? _profile(BuildContext context) {
    try {
      return BlocProvider.of<OnboardingBloc>(
        context,
        listen: true,
      ).state.profile;
    } on FlutterError {
      return null;
    }
  }

  void _seedFoods(OnboardingProfile? profile) {
    if (_seededFoods) return;
    _seededFoods = true;
    final favorites = profile?.favoriteFoods
        .map((food) => food.trim())
        .where((food) => food.isNotEmpty)
        .take(3)
        .toList();
    _foods.addAll(
      favorites == null || favorites.isEmpty ? _fallbackFoods : favorites,
    );
  }

  String _goalFor(OnboardingProfile? profile) =>
      _goal ?? profile?.goal ?? 'Eat healthier';

  Future<void> _pickGoal(OnboardingProfile? profile) async {
    final current = _goalFor(profile);
    final options = [
      if (!_goalOptions.any((g) => g.toLowerCase() == current.toLowerCase()))
        current,
      ..._goalOptions,
    ];
    final picked = await showAiPlanOptionsSheet<String>(
      context,
      title: 'Your goal',
      options: [for (final goal in options) (value: goal, label: goal)],
      selected: current,
    );
    if (picked != null && mounted) setState(() => _goal = picked);
  }

  Future<void> _pickMealPattern() async {
    final picked = await showAiPlanOptionsSheet<String>(
      context,
      title: 'Meals per day',
      options: _mealPatterns,
      selected: _mealPattern,
    );
    if (picked != null && mounted) setState(() => _mealPattern = picked);
  }

  void _addFood(String food) {
    final exists = _foods.any((f) => f.toLowerCase() == food.toLowerCase());
    if (!exists) setState(() => _foods.add(food));
  }

  Future<void> _pickStartDate() async {
    final picked = await showMealPlanDatePicker(
      context,
      initialDate: _startDate,
      helpText: 'Plan start date',
      firstDate: DateUtils.dateOnly(DateTime.now()),
    );
    if (picked != null && mounted) setState(() => _startDate = picked);
  }

  /// Whether the last generation asked for AI recipes.
  bool _askedForAi = false;

  void _generate(OnboardingProfile? profile) {
    FocusScope.of(context).unfocus();
    _askedForAi = _aiAllowed();
    context.read<MealPlanBloc>().add(
      MealPlanAiGenerationRequested(
        goal: _goalFor(profile),
        startDate: _startDate,
        durationDays: _duration,
        availableFoods: List.unmodifiable(_foods),
        mealPattern: _mealPattern,
        // The catalog is small, so the AI writes some meals too (owner
        // request, 2026-12-04), when the user allows sharing their context.
        includeAiRecipes: _askedForAi,
      ),
    );
  }

  bool _aiAllowed() {
    try {
      return context.read<ProfileBloc>().state.settings.allowAiContext;
    } catch (_) {
      return false;
    }
  }

  /// Opens a draft meal on top of this screen, so going back returns to the
  /// same draft and day: its recipe when it has one, otherwise the read-only
  /// planned meal details.
  void _openDraftMeal(DailyMealPlan day, PlannedMeal meal) {
    final router = GoRouter.maybeOf(context);
    if (router == null) return;
    // A recipe the AI wrote opens from the plan itself.
    final aiRecipe = plannedAiRecipe(meal);
    if (aiRecipe != null) {
      router.pushNamed(
        'recipe-details',
        queryParameters: {'id': aiRecipe.id},
        extra: aiRecipe,
      );
      return;
    }
    final recipeId = meal.recipeId;
    if (recipeId != null && recipeId.isNotEmpty) {
      router.pushNamed('recipe-details', queryParameters: {'id': recipeId});
      return;
    }
    router.pushNamed(
      'meal-details',
      queryParameters: const {'mode': 'planned'},
      extra: plannedMealAsLoggedMeal(day, meal, eaten: false),
    );
  }

  void _approve(MealPlanState state) {
    if (!state.hasDraft) return;
    setState(() => _approving = true);
    context.read<MealPlanBloc>().add(const MealPlanApproved());
  }

  void _goBack() {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else {
      Navigator.maybePop(context);
    }
  }

  bool _listenWhen(MealPlanState previous, MealPlanState current) {
    final generationDone = previous.isGeneratingAi && !current.isGeneratingAi;
    final approvalDone =
        _approving &&
        previous.status == MealPlanStatus.loading &&
        current.status != MealPlanStatus.loading;
    return generationDone || approvalDone;
  }

  void _onResult(BuildContext context, MealPlanState state) {
    final error = state.errorMessage;
    if (_approving) {
      setState(() => _approving = false);
      if (error != null || state.status == MealPlanStatus.failure) {
        AppToast.show(
          context,
          message: error ?? 'Couldn’t save your plan. Try again.',
          type: AppToastType.error,
        );
      } else {
        AppToast.show(
          context,
          message: state.feedbackMessage ?? 'Plan saved.',
          type: AppToastType.success,
        );
        _goBack();
      }
      return;
    }
    if (error != null) {
      AppToast.show(context, message: error, type: AppToastType.error);
      return;
    }
    final hasAiMeals = state.draftDays.any(
      (day) => day.meals.any((meal) => meal.isAiGenerated),
    );
    if (hasAiMeals) {
      AppToast.show(
        context,
        message: state.feedbackMessage ?? 'Draft plan ready.',
        type: AppToastType.success,
      );
    } else {
      AppToast.show(
        context,
        message: _askedForAi
            ? AiPlanGenerateScreen.aiUnavailableMessage
            : AiPlanGenerateScreen.aiOffMessage,
        type: AppToastType.info,
      );
    }
    // The draft appears below the fold; bring it into view.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _draftKey.currentContext;
      if (target != null && target.mounted) {
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile(context);
    _seedFoods(profile);

    return BlocConsumer<MealPlanBloc, MealPlanState>(
      listenWhen: _listenWhen,
      listener: _onResult,
      builder: (context, state) => AppOverlayScaffold(
        header: AppFlowHeader(
          title: 'Make room for good food.',
          subtitle: 'Build a plan, preview it, then edit',
          bodyHeight: AiPlanGenerateScreen.headerHeight,
          titleMaxLines: 2,
          onBack: _goBack,
        ),
        body: _buildBody(context, state, profile),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    MealPlanState state,
    OnboardingProfile? profile,
  ) {
    double v(double base) => AppResponsive.value(context, base);
    final draft = state.draftPlan;
    final allergies = profile?.activeAllergies.toList() ?? const <String>[];
    final generating = state.isGeneratingAi;
    final cycling = state.isCyclingMeal;
    final draftDays = state.draftDays;
    final days = draftDays.length;
    final dayIndex = draft == null ? 0 : draftDays.indexOf(draft);

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        v(20),
        AppOverlayScaffold.contentTop(
              context,
              AiPlanGenerateScreen.headerHeight,
            ) +
            v(22),
        v(20),
        MediaQuery.paddingOf(context).bottom + v(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildInputsCard(profile),
          SizedBox(height: v(20)),
          AiPlanAllergyCard(allergies: allergies),
          SizedBox(height: v(24)),
          AppActionButton(
            label: generating
                ? 'Generating draft…'
                : (draft == null
                      ? 'Generate draft plan'
                      : 'Generate new draft'),
            icon: Icons.sync_rounded,
            onPressed: generating || _approving
                ? null
                : () => _generate(profile),
          ),
          AiPlanHelperText(
            draft == null
                ? 'Drafts use your goal, foods and saved allergies. Nothing is '
                      'saved until you approve.'
                : 'Generated draft · Review meals and ingredients before '
                      'approving.',
            topGap: 10,
          ),
          if (draft != null) ...[
            SizedBox(key: _draftKey, height: v(28)),
            AiPlanSectionTitle(
              title: 'Make it your own',
              trailing: DateFormat('EEE, MMM d').format(draft.date),
            ),
            AiPlanHelperText(
              'Generate a new meal or replace one from Discover. Changes '
              'recalculate planned totals only — nothing is logged.'
              '${days > 1 ? ' Showing day ${dayIndex + 1} of your $days-day draft.' : ''}',
              topGap: 10,
            ),
            if (days > 1) ...[
              SizedBox(height: v(14)),
              AiPlanDayTabs(
                dates: [for (final day in draftDays) day.date],
                selectedIndex: dayIndex,
                onSelected: (index) => context.read<MealPlanBloc>().add(
                  MealPlanDraftDayChanged(index),
                ),
              ),
            ],
            SizedBox(height: v(16)),
            for (var i = 0; i < draft.meals.length; i++) ...[
              if (i > 0) SizedBox(height: v(20)),
              PlannedMealCard(
                meal: draft.meals[i],
                color: plannedMealCardColor,
                showActions: true,
                tapLabel: 'Open meal details',
                onTap: cycling || _approving
                    ? null
                    : () => _openDraftMeal(draft, draft.meals[i]),
                replaceLabel: 'Replace from Discover',
                isCycling: cycling && state.cyclingMealId == draft.meals[i].id,
                actionsEnabled: !cycling && !_approving,
                onCycleAlternative: () => context.read<MealPlanBloc>().add(
                  MealPlanAlternativeCycled(
                    mealId: draft.meals[i].id,
                    isForDraft: true,
                    includeAiRecipes: _aiAllowed(),
                  ),
                ),
                onReplaceFromDiscover: () =>
                    GoRouter.maybeOf(context)?.pushNamed(
                      'recipe-search',
                      queryParameters: {
                        'replaceMealId': draft.meals[i].id,
                        'isDraft': 'true',
                      },
                    ),
              ),
            ],
            SizedBox(height: v(24)),
            PlannedNutritionCard(
              nutrition: draft.nutrition,
              title: days > 1
                  ? 'Day ${dayIndex + 1} totals'
                  : 'Draft daily totals',
            ),
            SizedBox(height: v(28)),
            Semantics(
              header: true,
              child: Text(
                'Review ingredients before saving.',
                style: TextStyle(
                  color: AppColors.darkGreen,
                  fontSize: AppResponsive.font(context, 16),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            AiPlanHelperText(
              allergies.isEmpty
                  ? 'Confirm ingredients and portions above before saving.'
                  : 'Saved allergies (${allergies.join(', ')}) apply. Confirm '
                        'ingredient and cross-contact review above.',
              topGap: 8,
            ),
            SizedBox(height: v(16)),
            AppActionButton(
              label: _approving ? 'Saving plan…' : 'Approve & save plan',
              icon: Icons.check_rounded,
              onPressed: _approving || cycling || generating
                  ? null
                  : () => _approve(state),
            ),
            AiPlanHelperText(
              'Approving saves ${days > 1 ? 'all $days days' : 'this draft'} '
              'to your Meal Plan. No food is logged.',
              topGap: 10,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInputsCard(OnboardingProfile? profile) {
    final targets = profile?.effectiveTargets;
    final number = NumberFormat.decimalPattern();
    final diets =
        profile?.dietaryPreferences
            .where((diet) => diet != 'No preference')
            .toList() ??
        const <String>[];
    final mealsLabel = _mealPatterns
        .firstWhere((option) => option.value == _mealPattern)
        .label;

    return AiPlanInputsCard(
      children: [
        const AiPlanFieldLabel('Your goal'),
        AiPlanSelectField(
          label: 'Your goal',
          value: _goalFor(profile),
          onTap: () => _pickGoal(profile),
        ),
        if (targets != null)
          AiPlanHelperText(
            'Use current Home targets: ${number.format(targets.calories)} '
            'kcal · ${targets.proteinGrams} g protein · '
            '${targets.carbsGrams} g carbs · ${targets.fatGrams} g fat.',
            topGap: 8,
          ),
        const AiPlanFieldLabel('Start date'),
        AiPlanSelectField(
          label: 'Start date',
          value: DateFormat('EEEE, MMM d, y').format(_startDate),
          trailingIcon: Icons.calendar_today_rounded,
          onTap: _pickStartDate,
        ),
        const AiPlanFieldLabel('Plan duration'),
        AiPlanDurationPills(
          options: _durations,
          selected: _duration,
          onSelected: (days) => setState(() => _duration = days),
        ),
        const AiPlanFieldLabel('Meals per day'),
        AiPlanSelectField(
          label: 'Meals per day',
          value: mealsLabel,
          onTap: _pickMealPattern,
        ),
        const AiPlanFieldLabel('Dietary preferences'),
        AiPlanSelectField(
          label: 'Dietary preferences',
          value: '${diets.isEmpty ? 'No preference' : diets.join(', ')} · Edit',
          onTap: () =>
              GoRouter.maybeOf(context)?.pushNamed('profile-preferences'),
        ),
        const AiPlanHelperText(
          'Saved dietary pattern from Profile.',
          topGap: 8,
        ),
        const AiPlanFieldLabel('Available foods'),
        AiPlanFoodsInput(
          foods: _foods,
          onAdded: _addFood,
          onRemoved: (food) => setState(() => _foods.remove(food)),
        ),
        AiPlanHelperText(
          _foods.isEmpty
              ? 'No foods added. The draft uses your saved preferences.'
              : 'Foods you have · Edit or add. Other ingredients '
                    'may need shopping.',
          topGap: 12,
        ),
      ],
    );
  }
}
