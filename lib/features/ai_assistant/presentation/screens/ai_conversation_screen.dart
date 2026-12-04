import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../meals/domain/entities/logged_meal.dart';
import '../../../meals/domain/entities/meal_food_item.dart';
import '../../../meals/domain/entities/meal_nutrition.dart';
import '../../../meals/presentation/bloc/meals_bloc.dart';
import '../../../../core/widgets/app_meal_suggestion_card.dart';
import '../../../../core/widgets/app_flow_header.dart';
import '../../../meals/presentation/widgets/meal_saved_sheet.dart';
import '../../../onboarding/domain/entities/onboarding_profile.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';
import '../../../profile/presentation/bloc/profile_bloc.dart';
import '../../../recommendations/domain/entities/recipe.dart';
import '../../../recommendations/presentation/bloc/recommendations_bloc.dart';
import '../../domain/entities/ai_chat_message.dart';
import '../bloc/ai_assistant_bloc.dart';
import '../widgets/ai_conversation_widgets.dart';
import '../widgets/ai_generated_recipe_mapper.dart';
import '../../../../core/utils/calendar_days.dart';
import '../../../meals/domain/services/meal_slot_resolver.dart';

/// AI Conversation (Figma "AI Conversation", 206:6461, route `ai-chat`).
///
/// Replies come from the configured [AiAssistantBloc] repository, which is
/// currently local and rule-based; this screen only renders and dispatches.
class AiConversationScreen extends StatefulWidget {
  const AiConversationScreen({super.key, this.initialPrompt});

  /// A question put in the message box (not sent), for example from a tip.
  final String? initialPrompt;

  /// Header height below the status bar at the 390 reference width (the 171
  /// Figma assistant header).
  static const double headerHeight = 125;

  static const starterPrompts = [
    "What's for dinner?",
    'Hit my protein goal',
    'Meal ideas with salmon',
  ];

  @override
  State<AiConversationScreen> createState() => _AiConversationScreenState();
}

class _AiConversationScreenState extends State<AiConversationScreen> {
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();

  /// Message whose suggestion is being added to the diary.
  /// Id of the diary entry being saved from a suggestion card.
  String? _savingMealId;
  MealsState? _mealsStateAtSaveStart;

  @override
  void initState() {
    super.initState();
    final prompt = widget.initialPrompt?.trim();
    if (prompt != null && prompt.isNotEmpty) _inputController.text = prompt;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _bloc.add(const AiAssistantStarted());
      // Opening the chat again shows the latest message, not the top (owner
      // request, 2026-12-03). A new chat starts at its suggestions.
      if (mounted && _bloc.state.messages.isNotEmpty) _jumpToEnd();
    });
  }

  /// Jumps to the latest message once the list is laid out; the lazy list
  /// may grow as it builds, so it checks again on the next frames.
  void _jumpToEnd([int framesLeft = 3]) {
    if (!mounted || !_scrollController.hasClients) {
      if (framesLeft > 0) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _jumpToEnd(framesLeft - 1),
        );
      }
      return;
    }
    final position = _scrollController.position;
    position.jumpTo(position.maxScrollExtent);
    if (framesLeft > 0) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _jumpToEnd(framesLeft - 1),
      );
    }
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  AiAssistantBloc get _bloc => context.read<AiAssistantBloc>();

  T? _maybeRead<T extends StateStreamableSource<Object?>>(
    BuildContext context, {
    bool listen = false,
  }) {
    try {
      return BlocProvider.of<T>(context, listen: listen);
    } on FlutterError {
      return null;
    }
  }

  void _send(String text) {
    final prompt = text.trim();
    if (prompt.isEmpty) return;
    _inputController.clear();
    _bloc.add(AiMessageSubmitted(prompt));
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final target = _scrollController.position.maxScrollExtent;
      _scrollController
          .animateTo(
            target,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          )
          .then((_) {
            // Rows laid out during the scroll (the sent message, then the
            // typing bubble) can lengthen the list: finish at the true end.
            if (!mounted || !_scrollController.hasClients) return;
            final end = _scrollController.position.maxScrollExtent;
            if (_scrollController.offset < end) _scrollController.jumpTo(end);
          });
    });
  }

  void _goBack() {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else {
      Navigator.maybePop(context);
    }
  }

  /// "Flexitarian · No peanuts" from the saved profile.
  static String _profileLabel(OnboardingProfile? profile) {
    if (profile == null) return 'Your saved preferences';
    final diets = profile.dietaryPreferences
        .where((d) => d != 'No preference')
        .toList();
    final allergies = profile.activeAllergies
        .map((a) => 'No ${a.toLowerCase()}')
        .toList();
    return [
      diets.isEmpty ? 'Balanced' : diets.join(', '),
      if (allergies.isEmpty) 'No allergies saved' else ...allergies,
    ].join(' · ');
  }

  static String _dayLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    if (day == today) return 'Today';
    if (day == CalendarDays.add(today, -1)) return 'Yesterday';
    return DateFormat('EEE, MMM d').format(date);
  }

  static const _slots = ['Breakfast', 'Lunch', 'Dinner', 'Snack'];

  /// The meal slot the user asked about in [question] ("…for dinner?"),
  /// else the recipe's first slot, else [next], the next meal by the order
  /// of what was eaten.
  static String _slotFor(
    Recipe recipe, {
    String question = '',
    required String next,
  }) {
    final asked = question.toLowerCase();
    for (final slot in _slots) {
      if (asked.contains(slot.toLowerCase())) return slot;
    }
    for (final slot in _slots) {
      if (recipe.mealTypes.any((t) => t.toLowerCase() == slot.toLowerCase())) {
        return slot;
      }
    }
    return next;
  }

  /// The user message answered by the assistant message at [index].
  static String _questionBefore(List<AiChatMessage> messages, int index) {
    for (var i = index - 1; i >= 0; i--) {
      if (messages[i].sender == AiChatSender.user) return messages[i].text;
    }
    return '';
  }

  void _openRecipe(Recipe recipe) {
    if (AiGeneratedRecipeMapper.isGeneratedId(recipe.id)) {
      // Not in the catalog: the recipe itself travels to the details screen.
      GoRouter.maybeOf(context)?.pushNamed('recipe-details', extra: recipe);
      return;
    }
    _maybeRead<RecommendationsBloc>(
      context,
    )?.add(RecipeDetailsRequested(recipe.id));
    GoRouter.maybeOf(
      context,
    )?.pushNamed('recipe-details', queryParameters: {'id': recipe.id});
  }

  static String _mealIdFor(AiChatMessage message, int index) =>
      'chat-suggestion-${message.id}-$index';

  /// Logs the suggestion once per card: the id is stable, so a repeated save
  /// updates the same diary entry.
  void _addToDiary(
    AiChatMessage message,
    int index,
    Recipe recipe,
    String slot,
  ) {
    final mealsBloc = _maybeRead<MealsBloc>(context);
    if (mealsBloc == null) {
      AppToast.show(
        context,
        message: 'The food diary is unavailable right now.',
        type: AppToastType.warning,
      );
      return;
    }
    final now = DateTime.now();
    final meal = LoggedMeal(
      id: _mealIdFor(message, index),
      name: recipe.title,
      category: slot,
      timeLabel: DateFormat('h:mm a').format(now),
      servingLabel: message.fromAi
          ? '1 serving · Added from an AI suggestion'
          : '1 serving · Added from a suggestion',
      imageUrl: recipe.imageUrl,
      nutrition: MealNutrition.fromTotals(
        calories: recipe.calories,
        proteinGrams: recipe.proteinGrams,
        carbsGrams: recipe.carbsGrams,
        fatGrams: recipe.fatGrams,
      ),
      foods: [
        MealFoodItem(
          name: recipe.title,
          amount: '1',
          unit: 'serving',
          caloriesPer100g: recipe.calories.toDouble(),
          proteinPer100g: recipe.proteinGrams.toDouble(),
          carbsPer100g: recipe.carbsGrams.toDouble(),
          fatPer100g: recipe.fatGrams.toDouble(),
          gramsPerServing: 100,
        ),
      ],
      loggedAt: now,
      // A recipe the AI wrote is not in the catalog, so no link to open.
      recipeId: AiGeneratedRecipeMapper.isGeneratedId(recipe.id)
          ? null
          : recipe.id,
    );
    setState(() {
      _savingMealId = _mealIdFor(message, index);
      _mealsStateAtSaveStart = mealsBloc.state;
    });
    mealsBloc.add(MealSaveRequested(meal));
  }

  bool _listenForSave(MealsState previous, MealsState current) =>
      _savingMealId != null && !identical(current, _mealsStateAtSaveStart);

  void _onMealsChanged(BuildContext context, MealsState state) {
    final mealId = _savingMealId;
    final start = _mealsStateAtSaveStart;
    if (mealId == null || start == null) return;
    final saved =
        state.saveCounter > start.saveCounter &&
        state.lastSavedMeal?.id == mealId;
    if (saved) {
      setState(() => _savingMealId = _mealsStateAtSaveStart = null);
      showMealSavedConfirmation(context, savedMeal: state.lastSavedMeal!);
    } else if (state.status == MealsStatus.failure) {
      setState(() => _savingMealId = _mealsStateAtSaveStart = null);
      AppToast.show(
        context,
        message: 'Couldn’t add the suggestion to your diary. Try again.',
        type: AppToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = _maybeRead<OnboardingBloc>(
      context,
      listen: true,
    )?.state.profile;
    final recipes =
        _maybeRead<RecommendationsBloc>(context, listen: true)?.state.recipes ??
        const <Recipe>[];
    final profileState = _maybeRead<ProfileBloc>(context, listen: true)?.state;

    Widget screen = BlocConsumer<AiAssistantBloc, AiAssistantState>(
      listenWhen: (previous, current) =>
          current.messages.length != previous.messages.length ||
          current.isSending != previous.isSending,
      listener: (context, state) {
        _scrollToEnd();
        final error = state.errorMessage;
        // Load failures show inline; a failed reply gets a toast.
        if (error != null && state.status != AiAssistantStatus.failure) {
          AppToast.show(context, message: error, type: AppToastType.error);
        }
      },
      builder: (context, state) => AppOverlayScaffold(
        header: AppFlowHeader(
          title: 'Let’s talk dinner.',
          subtitle: 'AI assistant · Ideas that fit your day',
          bodyHeight: AiConversationScreen.headerHeight,
          trailingLabel: 'NutriVision AI',
          onBack: _goBack,
        ),
        body: Column(
          children: [
            Expanded(
              child: _buildConversation(
                context,
                state,
                profile,
                recipes,
                profileState,
              ),
            ),
            _buildComposer(context, state),
          ],
        ),
      ),
    );

    if (_maybeRead<MealsBloc>(context) != null) {
      screen = BlocListener<MealsBloc, MealsState>(
        listenWhen: _listenForSave,
        listener: _onMealsChanged,
        child: screen,
      );
    }
    return screen;
  }

  Widget _buildConversation(
    BuildContext context,
    AiAssistantState state,
    OnboardingProfile? profile,
    List<Recipe> recipes,
    ProfileState? profileState,
  ) {
    double v(double base) => AppResponsive.value(context, base);
    final messages = state.messages;
    final loading =
        messages.isEmpty &&
        (state.status == AiAssistantStatus.initial ||
            state.status == AiAssistantStatus.loading);
    final failed =
        messages.isEmpty && state.status == AiAssistantStatus.failure;
    final lastSuggestionIndex = messages.lastIndexWhere(
      (m) =>
          m.sender == AiChatSender.assistant && m.suggestedRecipeIds.isNotEmpty,
    );
    final gap = SizedBox(height: v(20));
    final profileBloc = _maybeRead<ProfileBloc>(context);
    final settings = profileState?.settings;
    final profileLoaded = profileState?.status == ProfileStatus.loaded;

    return ListView(
      controller: _scrollController,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        v(20),
        AppOverlayScaffold.contentTop(
              context,
              AiConversationScreen.headerHeight,
            ) +
            v(20),
        v(20),
        v(16),
      ),
      children: [
        AiAssistantBubble(
          text:
              'Hi! I’m your NutriVision AI. I can suggest meals, track '
              'nutrients, and help you hit your goals — guided by your saved '
              'preferences and allergies.',
          footer: AiProfileChip(label: _profileLabel(profile)),
        ),
        gap,
        AiPromptSuggestions(
          prompts: AiConversationScreen.starterPrompts,
          onSelected: state.isSending || failed ? null : _send,
        ),
        gap,
        if (settings != null && profileLoaded && !settings.allowAiContext) ...[
          AiContextBanner(
            onTurnOn: () => profileBloc?.add(
              ProfileSettingsUpdated(settings.copyWith(allowAiContext: true)),
            ),
          ),
          gap,
        ],
        if (loading)
          Padding(
            padding: EdgeInsets.all(v(24)),
            child: const Center(
              child: CircularProgressIndicator(color: AppColors.green),
            ),
          )
        else if (failed)
          AiStatusMessage(
            title: 'Couldn’t load your conversation',
            actionLabel: 'Try again',
            onAction: () => _bloc.add(const AiAssistantStarted()),
          )
        else if (messages.isNotEmpty) ...[
          AiConversationMeta(_dayLabel(messages.first.timestamp)),
          gap,
          for (var i = 0; i < messages.length; i++) ...[
            if (i > 0) gap,
            ..._buildMessage(
              messages[i],
              recipes,
              question: _questionBefore(messages, i),
              canRefresh: i == lastSuggestionIndex && !state.isSending,
            ),
          ],
        ],
        if (state.isSending) ...[gap, const AiReplyPendingBubble()],
        if (messages.isNotEmpty && !state.isSending) ...[
          SizedBox(height: v(8)),
          Center(
            child: TextButton.icon(
              onPressed: () => _bloc.add(const AiHistoryCleared()),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.darkGreen,
                minimumSize: Size(0, v(44)),
              ),
              icon: Icon(Icons.refresh_rounded, size: v(18)),
              label: Text(
                'Start a new chat',
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 14),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  List<Widget> _buildMessage(
    AiChatMessage message,
    List<Recipe> recipes, {
    required String question,
    required bool canRefresh,
  }) {
    if (message.sender == AiChatSender.user) {
      return [AiUserBubble(text: message.text)];
    }
    // Recipes the AI wrote come first, then catalog ones (owner request,
    // 2026-12-04: a mix that favours the AI's own recipes).
    final found = <Recipe>[
      for (var g = 0; g < message.generatedRecipes.length; g++)
        message.generatedRecipes[g].toRecipe(
          '${AiGeneratedRecipeMapper.idPrefix}${message.id}:$g',
        ),
      for (final id in message.suggestedRecipeIds)
        ...recipes.where((r) => r.id == id).take(1),
    ];
    final next = MealSlotResolver.nextSlot(
      _maybeRead<MealsBloc>(context)?.state.meals ?? const [],
      DateTime.now(),
    );
    final hasGenerated = message.generatedRecipes.isNotEmpty;
    final localNote = message.fromAi
        ? null
        : 'Reply from the built-in assistant; the AI service was not used.';
    if (found.isEmpty) {
      return [AiAssistantBubble(text: message.text, note: localNote)];
    }

    final labelAi = message.fromAi;
    final cardNote =
        'Checked against the ingredients the recipes list, which may be '
        'incomplete. Always read the label for allergens.'
        '${hasGenerated ? ' Recipes written by the AI have estimated values.' : ''}';
    final firstSlot = _slotFor(found.first, question: question, next: next);
    return [
      AiAssistantBubble(
        text: message.text,
        note: localNote == null ? cardNote : '$localNote $cardNote',
      ),
      for (var i = 0; i < found.length; i++) ...[
        SizedBox(height: AppResponsive.value(context, 20)),
        Builder(
          builder: (context) {
            final recipe = found[i];
            final slot = _slotFor(recipe, question: question, next: next);
            final slotName = slot.toLowerCase();
            final isLast = i == found.length - 1;
            return AppMealSuggestionCard(
              label: AiGeneratedRecipeMapper.isGeneratedId(recipe.id)
                  ? 'AI-generated recipe'
                  : labelAi
                  ? 'AI suggestion'
                  : 'Suggested for you',
              title: recipe.title,
              description: recipe.description,
              tag: 'For $slotName',
              imageUrl: recipe.imageUrl,
              calories: recipe.calories,
              proteinGrams: recipe.proteinGrams,
              carbsGrams: recipe.carbsGrams,
              fatGrams: recipe.fatGrams,
              onTap: () => _openRecipe(recipe),
              onAddToDiary: _savingMealId == _mealIdFor(message, i)
                  ? null
                  : () => _addToDiary(message, i, recipe, slot),
              onRefresh: canRefresh && isLast
                  ? () => _send(
                      'Could you suggest another '
                      '${_slotFor(found.first, question: question, next: next).toLowerCase()}?',
                    )
                  : null,
              refreshLabel: 'Suggest another ${firstSlot.toLowerCase()}',
            );
          },
        ),
      ],
    ];
  }

  Widget _buildComposer(BuildContext context, AiAssistantState state) {
    double v(double base) => AppResponsive.value(context, base);
    final failed =
        state.messages.isEmpty && state.status == AiAssistantStatus.failure;
    return ColoredBox(
      color: AppColors.cream,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(v(20), v(8), v(20), v(12)),
          child: AiComposer(
            controller: _inputController,
            onSend: state.isSending || failed ? null : _send,
          ),
        ),
      ),
    );
  }
}
