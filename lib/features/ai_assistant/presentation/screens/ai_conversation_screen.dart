import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../meals/domain/entities/logged_meal.dart';
import '../../../meals/domain/entities/meal_draft.dart';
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

/// AI Conversation (Figma "AI Conversation", 206:6461, route `ai-chat`).
///
/// Replies come from the configured [AiAssistantBloc] repository, which is
/// currently local and rule-based; this screen only renders and dispatches.
class AiConversationScreen extends StatefulWidget {
  const AiConversationScreen({super.key});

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
  String? _savingMessageId;
  MealsState? _mealsStateAtSaveStart;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _bloc.add(const AiAssistantStarted());
    });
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
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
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
    if (day == today.subtract(const Duration(days: 1))) return 'Yesterday';
    return DateFormat('EEE, MMM d').format(date);
  }

  static const _slots = ['Breakfast', 'Lunch', 'Dinner', 'Snack'];

  /// The meal slot the user asked about in [question] ("…for dinner?"),
  /// else the recipe's first slot, else the slot for the current time.
  static String _slotFor(Recipe recipe, {String question = ''}) {
    final asked = question.toLowerCase();
    for (final slot in _slots) {
      if (asked.contains(slot.toLowerCase())) return slot;
    }
    for (final slot in _slots) {
      if (recipe.mealTypes.any((t) => t.toLowerCase() == slot.toLowerCase())) {
        return slot;
      }
    }
    return MealDraft.inferCategoryForTime(DateTime.now());
  }

  /// The user message answered by the assistant message at [index].
  static String _questionBefore(List<AiChatMessage> messages, int index) {
    for (var i = index - 1; i >= 0; i--) {
      if (messages[i].sender == AiChatSender.user) return messages[i].text;
    }
    return '';
  }

  void _openRecipe(Recipe recipe) {
    _maybeRead<RecommendationsBloc>(
      context,
    )?.add(RecipeDetailsRequested(recipe.id));
    GoRouter.maybeOf(
      context,
    )?.pushNamed('recipe-details', queryParameters: {'id': recipe.id});
  }

  /// Logs the suggestion once per message: the id is stable, so a repeated
  /// save updates the same diary entry.
  void _addToDiary(AiChatMessage message, Recipe recipe, String slot) {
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
      id: 'chat-suggestion-${message.id}',
      name: recipe.title,
      category: slot,
      timeLabel: DateFormat('h:mm a').format(now),
      servingLabel: '1 serving · Added from AI suggestion',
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
      recipeId: recipe.id,
    );
    setState(() {
      _savingMessageId = message.id;
      _mealsStateAtSaveStart = mealsBloc.state;
    });
    mealsBloc.add(MealSaveRequested(meal));
  }

  bool _listenForSave(MealsState previous, MealsState current) =>
      _savingMessageId != null && !identical(current, _mealsStateAtSaveStart);

  void _onMealsChanged(BuildContext context, MealsState state) {
    final messageId = _savingMessageId;
    final start = _mealsStateAtSaveStart;
    if (messageId == null || start == null) return;
    final saved =
        state.saveCounter > start.saveCounter &&
        state.lastSavedMeal?.id == 'chat-suggestion-$messageId';
    if (saved) {
      setState(() => _savingMessageId = _mealsStateAtSaveStart = null);
      showMealSavedConfirmation(context, savedMeal: state.lastSavedMeal!);
    } else if (state.status == MealsStatus.failure) {
      setState(() => _savingMessageId = _mealsStateAtSaveStart = null);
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
      (m) => m.sender == AiChatSender.assistant && m.suggestedRecipeId != null,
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
          AiConversationMeta(
            '${_dayLabel(messages.first.timestamp)} · '
            'Based on your latest food log',
          ),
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
    Recipe? recipe;
    for (final r in recipes) {
      if (r.id == message.suggestedRecipeId) recipe = r;
    }
    if (recipe == null) return [AiAssistantBubble(text: message.text)];

    final slot = _slotFor(recipe, question: question);
    final slotName = slot.toLowerCase();
    final found = recipe;
    return [
      AiAssistantBubble(
        text: message.text,
        note:
            'Checked against the ingredients the recipe lists, which may be '
            'incomplete. Always read the label for allergens.',
      ),
      SizedBox(height: AppResponsive.value(context, 20)),
      AppMealSuggestionCard(
        title: found.title,
        description: found.description,
        tag: 'For $slotName',
        imageUrl: found.imageUrl,
        calories: found.calories,
        proteinGrams: found.proteinGrams,
        carbsGrams: found.carbsGrams,
        fatGrams: found.fatGrams,
        onTap: () => _openRecipe(found),
        onAddToDiary: _savingMessageId == message.id
            ? null
            : () => _addToDiary(message, found, slot),
        onRefresh: canRefresh
            ? () => _send('Could you suggest another $slotName?')
            : null,
        refreshLabel: 'Suggest another $slotName',
      ),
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
