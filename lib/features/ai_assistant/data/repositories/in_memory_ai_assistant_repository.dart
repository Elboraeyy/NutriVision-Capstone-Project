import 'dart:async';
import 'dart:convert';

import '../../../../core/storage/local_key_value_store.dart';
import '../../../../core/storage/user_scope_gate.dart';
import '../../../../core/utils/allergens.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../meals/domain/repositories/meals_repository.dart';
import '../../../onboarding/domain/entities/nutrition_targets.dart';
import '../../../onboarding/domain/entities/onboarding_profile.dart';
import '../../../onboarding/domain/repositories/onboarding_repository.dart';
import '../../../onboarding/domain/services/nutrition_target_calculator.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../../recommendations/domain/entities/recipe.dart';
import '../../../recommendations/domain/repositories/recommendations_repository.dart';
import '../../../water_tracker/domain/repositories/water_repository.dart';
import '../../domain/entities/ai_chat_message.dart';
import '../../domain/entities/ai_generated_recipe.dart';
import '../../domain/repositories/ai_assistant_repository.dart';
import '../datasources/ai_chat_remote_data_source.dart';
import '../models/ai_chat_request.dart';
import '../services/ai_recipe_ranker.dart';
import '../../../meals/domain/services/meal_slot_resolver.dart';

/// Persistent local [AiAssistantRepository] answering with live user targets,
/// logged intake, hydration status, and allergy-safe recipes until a remote
/// LLM endpoint is connected.
class InMemoryAiAssistantRepository implements AiAssistantRepository {
  InMemoryAiAssistantRepository({
    LocalKeyValueStore? store,
    AuthRepository? authRepository,
    OnboardingRepository? onboardingRepository,
    MealsRepository? mealsRepository,
    WaterRepository? waterRepository,
    RecommendationsRepository? recommendationsRepository,
    ProfileRepository? profileRepository,
    AiChatRemoteDataSource? remote,
    this.remoteTimeout = const Duration(seconds: 24),
  }) : _store = store,
       _authRepository = authRepository,
       _onboardingRepository = onboardingRepository,
       _mealsRepository = mealsRepository,
       _waterRepository = waterRepository,
       _recommendationsRepository = recommendationsRepository,
       _profileRepository = profileRepository,
       _remote = remote {
    _authSub = _authRepository?.userChanges.listen((_) {
      unawaited(_reloadFromStore());
    });
  }

  static const _storagePrefix = 'ai_chat_v1';
  static const _guestScope = 'guest';

  final LocalKeyValueStore? _store;
  final AuthRepository? _authRepository;
  final OnboardingRepository? _onboardingRepository;
  final MealsRepository? _mealsRepository;
  final WaterRepository? _waterRepository;
  final RecommendationsRepository? _recommendationsRepository;
  final ProfileRepository? _profileRepository;
  final AiChatRemoteDataSource? _remote;

  /// Longest wait for the AI proxy overall; after it the local reply is used.
  final Duration remoteTimeout;
  final StreamController<List<AiChatMessage>> _messagesController =
      StreamController<List<AiChatMessage>>.broadcast();

  final List<AiChatMessage> _messages = [];
  StreamSubscription<dynamic>? _authSub;
  late final UserScopeGate _gate = UserScopeGate(() => _currentScope);

  String get _currentScope => _authRepository?.currentScopeId ?? 'guest';

  static String _keyFor(String scope) => '${_storagePrefix}_$scope';

  @override
  Stream<List<AiChatMessage>> get messagesStream => _messagesController.stream;

  @override
  Future<void> initialize() => _gate.ensureLoaded(_load);

  Future<void Function()> _load(String scope) async {
    final stored = await _readStored(scope);
    return () {
      _messages
        ..clear()
        ..addAll(stored);
    };
  }

  Future<List<AiChatMessage>> _readStored(String scope) async {
    final rawString = await _store?.getString(_keyFor(scope));
    if (rawString == null || rawString.isEmpty) return const [];
    try {
      final decoded = jsonDecode(rawString);
      if (decoded is! List<dynamic>) return const [];
      return [
        for (final item in decoded)
          if (item is Map<String, dynamic>) AiChatMessage.fromJson(item),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> _reloadFromStore() async {
    _gate.invalidate();
    await initialize();
    _emitMessages();
  }

  /// Saves [_messages] under [scope]; the list is encoded before any `await`.
  Future<void> _persist(String scope) async {
    await _store?.setString(
      _keyFor(scope),
      jsonEncode(_messages.map((m) => m.toJson()).toList(growable: false)),
    );
  }

  void _emitMessages() {
    if (!_messagesController.isClosed) {
      _messagesController.add(List.unmodifiable(_messages));
    }
  }

  @override
  Future<List<AiChatMessage>> getHistory() async {
    await initialize();
    return List.unmodifiable(_messages);
  }

  @override
  Future<AiChatMessage> sendMessage(String prompt) async {
    // The whole exchange belongs to the account signed in now.
    final scope = await _gate.ensureLoaded(_load);
    final trimmed = prompt.trim();
    final now = DateTime.now();

    final userMessage = AiChatMessage(
      id: 'msg_u_${now.microsecondsSinceEpoch}',
      sender: AiChatSender.user,
      text: trimmed,
      timestamp: now,
    );
    // The earlier messages of this exchange, taken before any await (an
    // account switch can clear [_messages] meanwhile).
    final previous = List<AiChatMessage>.of(_messages);
    _messages.add(userMessage);

    final profile = _onboardingRepository?.draft ?? const OnboardingProfile();
    final targets =
        _onboardingRepository?.effectiveTargets ??
        NutritionTargetCalculator.calculate(profile);
    final todayMeals = await _mealsRepository?.getMealsForDate(now) ?? const [];
    final consumedKcal = todayMeals.fold<int>(
      0,
      (sum, m) => sum + (m.isEaten ? m.nutrition.calories : 0),
    );
    final consumedProtein = todayMeals.fold<int>(
      0,
      (sum, m) => sum + (m.isEaten ? m.nutrition.proteinGrams : 0),
    );
    final remainingKcal = (targets.calories - consumedKcal).clamp(
      0,
      targets.calories,
    );
    final remainingProtein = (targets.proteinGrams - consumedProtein).clamp(
      0,
      targets.proteinGrams,
    );
    // Carbs and fat too, so the AI can close a protein gap without going
    // over them (owner request, 2026-12-03).
    final consumedCarbs = todayMeals.fold<int>(
      0,
      (sum, m) => sum + (m.isEaten ? m.nutrition.carbsGrams : 0),
    );
    final consumedFat = todayMeals.fold<int>(
      0,
      (sum, m) => sum + (m.isEaten ? m.nutrition.fatGrams : 0),
    );
    final remainingCarbs = (targets.carbsGrams - consumedCarbs).clamp(
      0,
      targets.carbsGrams,
    );
    final remainingFat = (targets.fatGrams - consumedFat).clamp(
      0,
      targets.fatGrams,
    );
    final water = await _waterRepository?.getTodayWater();
    final safeRecipes =
        await _recommendationsRepository?.getRecommendedRecipes() ?? const [];

    final lower = trimmed.toLowerCase();
    String replyText;
    String? suggestedId;
    var suggestedIds = const <String>[];
    var source = AiReplySource.local;
    var generatedRecipes = const <AiGeneratedRecipe>[];

    if (lower.contains('water') || lower.contains('hydrat')) {
      final consumedWater = water?.consumedMl ?? 0;
      final goalWater = targets.waterMl;
      final remWater = (goalWater - consumedWater).clamp(0, goalWater);
      replyText =
          'You have logged $consumedWater ml of your $goalWater ml water goal today ($remWater ml remaining).';
    } else if (safeRecipes.isNotEmpty &&
        (lower.contains('recipe') ||
            lower.contains('meal') ||
            lower.contains('dinner') ||
            lower.contains('lunch') ||
            lower.contains('breakfast') ||
            lower.contains('snack') ||
            lower.contains('salmon') ||
            lower.contains('chicken') ||
            lower.contains('protein'))) {
      final matching = safeRecipes.where((r) {
        final inTitle = r.title.toLowerCase();
        final inTypes = r.mealTypes.map((e) => e.toLowerCase()).join(' ');
        if (lower.contains('breakfast') && inTypes.contains('breakfast')) {
          return true;
        }
        if (lower.contains('dinner') && inTypes.contains('dinner')) {
          return true;
        }
        if (lower.contains('lunch') && inTypes.contains('lunch')) {
          return true;
        }
        if (lower.contains('snack') && inTypes.contains('snack')) {
          return true;
        }
        if (lower.contains('salmon') && inTitle.contains('salmon')) {
          return true;
        }
        if (lower.contains('chicken') && inTitle.contains('chicken')) {
          return true;
        }
        return false;
      }).toList();
      // "Another"/"different" asks for a recipe not suggested before; the
      // list starts over once every option has been suggested.
      final wantsAnother =
          lower.contains('another') || lower.contains('different');
      final suggested = _messages.expand((m) => m.suggestedRecipeIds).toSet();
      final pool = matching.isNotEmpty ? matching : safeRecipes;
      final fresh = wantsAnother
          ? pool.where((r) => !suggested.contains(r.id)).toList()
          : pool;
      final pick = fresh.isNotEmpty
          ? fresh.first
          : (pool.firstWhere(
              (r) => r.id != _lastSuggestedId,
              orElse: () => pool.first,
            ));
      suggestedId = pick.id;
      final allergyNote = profile.activeAllergies.isEmpty
          ? ''
          : ' (none of its listed ingredients is ${profile.activeAllergies.join(', ')}; still check the label)';
      replyText =
          'With $remainingKcal kcal and $remainingProtein g protein remaining today, try "${pick.title}" (${pick.calories} kcal, ${pick.protein} protein)$allergyNote.';
    } else if (_asksAboutProgress(lower)) {
      replyText =
          'Today you are at $consumedKcal / ${targets.calories} kcal ($consumedProtein g / ${targets.proteinGrams} g protein). You have $remainingKcal kcal remaining for your ${profile.goal?.toLowerCase() ?? 'nutrition'} target.';
    } else {
      // Not a question this rule-based reply understands (for example a
      // message in another language while the AI service is unavailable).
      replyText =
          "I can't answer that right now. I can help with your calories and protein today, water, and meal ideas, for example \"What's for dinner?\". So far today: $consumedKcal / ${targets.calories} kcal.";
    }

    final remoteReply = await _askRemote(
      scope: scope,
      message: trimmed,
      previous: previous,
      profile: profile,
      targets: targets,
      consumedKcal: consumedKcal,
      consumedProtein: consumedProtein,
      remainingKcal: remainingKcal,
      remainingProtein: remainingProtein,
      consumedCarbs: consumedCarbs,
      remainingCarbs: remainingCarbs,
      consumedFat: consumedFat,
      remainingFat: remainingFat,
      waterMl: water?.consumedMl ?? 0,
      recipes: safeRecipes,
    );
    if (remoteReply != null) {
      replyText = remoteReply.text;
      suggestedIds = remoteReply.recipeIds;
      generatedRecipes = remoteReply.generatedRecipes;
      source = AiReplySource.ai;
    } else if (suggestedId != null) {
      suggestedIds = [suggestedId];
    }

    final assistantMessage = AiChatMessage(
      id: 'msg_a_${DateTime.now().microsecondsSinceEpoch}',
      sender: AiChatSender.assistant,
      text: replyText,
      timestamp: DateTime.now(),
      suggestedRecipeIds: suggestedIds,
      source: source,
      generatedRecipes: generatedRecipes,
    );
    if (_gate.loadedScope != scope || _currentScope != scope) {
      // The account changed while the reply was prepared from that account's
      // data: keep the question in its own history, never show or store the
      // reply for the new account.
      await _store?.setString(
        _keyFor(scope),
        jsonEncode(
          [
            ...await _readStored(scope),
            userMessage,
          ].map((m) => m.toJson()).toList(growable: false),
        ),
      );
      throw StateError('The account changed while replying.');
    }
    _messages.add(assistantMessage);
    await _persist(scope);
    _emitMessages();
    return assistantMessage;
  }

  /// Whether [lower] asks how the day is going (calories, protein, targets).
  static bool _asksAboutProgress(String lower) => const [
    'kcal',
    'calorie',
    'how am i',
    'how many',
    'how much',
    'target',
    'goal',
    'progress',
    'remaining',
    'left',
    'today',
    'eaten',
    'status',
  ].any(lower.contains);

  /// The AI proxy's reply, or null when the local reply should be used (no
  /// proxy, not signed in, or the proxy could not give a valid answer).
  Future<AiRemoteReply?> _askRemote({
    required String scope,
    required String message,
    required List<AiChatMessage> previous,
    required OnboardingProfile profile,
    required NutritionTargets targets,
    required int consumedKcal,
    required int consumedProtein,
    required int remainingKcal,
    required int remainingProtein,
    required int consumedCarbs,
    required int remainingCarbs,
    required int consumedFat,
    required int remainingFat,
    required int waterMl,
    required List<Recipe> recipes,
  }) async {
    final remote = _remote;
    if (remote == null || scope == _guestScope) return null;

    // "AI context" decides what leaves the device. Without the profile
    // repository the setting is unknown, so no context is shared.
    var shareContext = false;
    try {
      shareContext =
          (await _profileRepository?.getSettings())?.allowAiContext ?? false;
    } on Object {
      shareContext = false;
    }

    final now = DateTime.now();
    // The next meal by the order of what was eaten, not the clock (owner
    // decision, 2026-12-04).
    final slot = MealSlotResolver.nextSlot(
      await _mealsRepository?.getRecentMeals() ?? const [],
      now,
    );
    final offered = shareContext
        ? AiRecipeRanker.rank(
            recipes,
            question: message,
            slot: slot,
            remainingKcal: remainingKcal,
            limit: _maxCandidates,
          )
        : const <Recipe>[];
    final candidates = [
      for (final recipe in offered)
        AiCandidateRecipe(
          id: recipe.id,
          title: recipe.title,
          calories: recipe.calories,
          protein: recipe.protein,
          carbs: recipe.carbs,
          fat: recipe.fat,
          mealTypes: recipe.mealTypes.map((t) => t.toLowerCase()).toList(),
        ),
    ];
    final request = AiChatRequest(
      message: message,
      history: _historyFor(previous),
      context: shareContext
          ? AiNutritionContext(
              localTime:
                  '${now.hour.toString().padLeft(2, '0')}:'
                  '${now.minute.toString().padLeft(2, '0')}',
              mealSlot: slot,
              goal: profile.goal,
              dietaryPreferences: profile.dietaryPreferences.toList(),
              allergies: profile.activeAllergies.toList(),
              targets: {
                'calories': targets.calories,
                'proteinGrams': targets.proteinGrams,
                'carbsGrams': targets.carbsGrams,
                'fatGrams': targets.fatGrams,
                'waterMl': targets.waterMl,
              },
              today: {
                'consumedKcal': consumedKcal,
                'consumedProtein': consumedProtein,
                'remainingKcal': remainingKcal,
                'remainingProtein': remainingProtein,
                'consumedCarbs': consumedCarbs,
                'remainingCarbs': remainingCarbs,
                'consumedFat': consumedFat,
                'remainingFat': remainingFat,
                'waterMl': waterMl,
              },
            )
          : null,
      candidates: candidates,
    );

    try {
      final reply = await remote.ask(request).timeout(remoteTimeout);
      var text = reply.text.trim();
      if (text.isEmpty || text.length > _maxReplyChars) return null;

      // A recipe card is shown only for a recipe that was offered AND is
      // named in the reply, so the cards always match what was said.
      final plain = _plain(text);
      final byId = {for (final r in offered) r.id: r};
      var ids = <String>{
        for (final id in reply.recipeIds)
          if (byId[id] != null && plain.contains(_plain(byId[id]!.title))) id,
      }.take(3).toList();

      // Safety net on top of the allergy-safe candidates: a reply that
      // mentions something on the user's allergy list gets no cards and a
      // warning.
      final mentioned = Allergens.matching(
        Allergens.detect([_withoutNegations(text)]),
        profile.activeAllergies,
      );
      if (mentioned.isNotEmpty) {
        ids = const [];
        text =
            '$text\n\nNote: this mentions ${mentioned.join(', ')}, which is '
            'on your allergy list. Check the ingredients before you eat it.';
      }
      // Recipes the AI wrote itself: at most two, once each (the title may
      // be in another language than the reply), and never when an ingredient is on the user's
      // allergy list (checked here from the ingredient names).
      var generated = <AiGeneratedRecipe>[];
      final seenTitles = <String>{};
      final removedFor = <String>{};
      for (final recipe in reply.generatedRecipes) {
        final key = _plain(recipe.title);
        if (key.isEmpty || !seenTitles.add(key)) {
          continue;
        }
        final hit = Allergens.matching(
          recipe.allergens,
          profile.activeAllergies,
        );
        if (hit.isNotEmpty) {
          removedFor.addAll(hit);
          continue;
        }
        generated.add(recipe);
        if (generated.length >= 2) break;
      }
      // Generated recipes were checked above from their own ingredients, so
      // a mention in the reply text does not remove them.
      if (removedFor.isNotEmpty) {
        text =
            '$text\n\nNote: I left out a recipe because it contains '
            '${removedFor.join(', ')}, which is on your allergy list.';
      }
      return AiRemoteReply(
        text: text,
        recipeIds: ids,
        generatedRecipes: generated,
      );
    } on Object {
      // Offline, timeout, quota, or a bad answer: the local reply is used.
      return null;
    }
  }

  static const _maxCandidates = 16;
  static const _historyTurns = 6;
  static const _maxReplyChars = 1200;

  String? get _lastSuggestedId {
    for (final message in _messages.reversed) {
      final id = message.suggestedRecipeId;
      if (id != null) return id;
    }
    return null;
  }

  /// The earlier turns sent to the AI as context: the user's messages and the
  /// AI's own replies. The built-in assistant's replies (and the question each
  /// one answered) are left out, so the model does not imitate them.
  static List<AiHistoryTurn> _historyFor(List<AiChatMessage> previous) {
    final turns = <AiHistoryTurn>[];
    for (var i = 0; i < previous.length; i++) {
      final message = previous[i];
      if (message.sender == AiChatSender.assistant) {
        if (message.fromAi) {
          turns.add(AiHistoryTurn(fromUser: false, text: message.text));
        }
        continue;
      }
      final next = i + 1 < previous.length ? previous[i + 1] : null;
      final answeredLocally =
          next != null && next.sender == AiChatSender.assistant && !next.fromAi;
      if (!answeredLocally) {
        turns.add(AiHistoryTurn(fromUser: true, text: message.text));
      }
    }
    return turns.length <= _historyTurns
        ? turns
        : turns.sublist(turns.length - _historyTurns);
  }

  /// [text] without the phrases that say a food is NOT there ("dairy-free",
  /// "without nuts", "no eggs", "avoid gluten"), so an allergy check on a
  /// reply does not fire on them. A list after the negation counts too: "it
  /// avoids all tomato, milk, and egg ingredients" (owner report, 2026-12-04).
  static String _withoutNegations(String text) =>
      text.toLowerCase().replaceAll(_negatedFoods, ' ');

  static final _negatedFoods = () {
    // One or two words; the second is never a joining word.
    const item = r'[\w-]+(?:\s+(?!and\b|or\b|nor\b|but\b|with\b)[\w-]+)?';
    const negation =
        r'(?:without|no|not|avoid(?:s|ed|ing)?|skip(?:s|ped|ping)?|'
        r'exclud(?:e|es|ed|ing)|free\s+(?:of|from)|contains?\s+no)';
    return RegExp(
      r'\b\w+[- ]free\b(?!\s+(?:of|from)\b)|\b' +
          negation +
          r'\s+(?:all\s+|any\s+)?' +
          item +
          r'(?:\s*,\s*(?:and\s+|or\s+)?' +
          item +
          r'|\s+(?:and|or|nor)\s+' +
          item +
          r')*',
    );
  }();

  /// Lowercase words only, without "and" and symbols, so "Chicken & quinoa
  /// bowl" and "chicken and quinoa bowl" compare equal.
  static String _plain(String text) => text
      .toLowerCase()
      .replaceAll('&', ' ')
      .replaceAll(RegExp(r'[^a-z0-9\u0600-\u06ff ]'), ' ')
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty && w != 'and')
      .join(' ');

  @override
  Future<void> clearHistory() async {
    final scope = await _gate.ensureLoaded(_load);
    _messages.clear();
    await _persist(scope);
    _emitMessages();
  }

  void dispose() {
    _authSub?.cancel();
    _messagesController.close();
  }
}
