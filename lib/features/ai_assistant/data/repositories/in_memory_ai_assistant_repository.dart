import 'dart:async';
import 'dart:convert';

import '../../../../core/storage/local_key_value_store.dart';
import '../../../../core/storage/user_scope_gate.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../meals/domain/repositories/meals_repository.dart';
import '../../../onboarding/domain/entities/onboarding_profile.dart';
import '../../../onboarding/domain/repositories/onboarding_repository.dart';
import '../../../onboarding/domain/services/nutrition_target_calculator.dart';
import '../../../recommendations/domain/repositories/recommendations_repository.dart';
import '../../../water_tracker/domain/repositories/water_repository.dart';
import '../../domain/entities/ai_chat_message.dart';
import '../../domain/repositories/ai_assistant_repository.dart';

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
  }) : _store = store,
       _authRepository = authRepository,
       _onboardingRepository = onboardingRepository,
       _mealsRepository = mealsRepository,
       _waterRepository = waterRepository,
       _recommendationsRepository = recommendationsRepository {
    _authSub = _authRepository?.userChanges.listen((_) {
      unawaited(_reloadFromStore());
    });
  }

  static const _storagePrefix = 'ai_chat_v1';

  final LocalKeyValueStore? _store;
  final AuthRepository? _authRepository;
  final OnboardingRepository? _onboardingRepository;
  final MealsRepository? _mealsRepository;
  final WaterRepository? _waterRepository;
  final RecommendationsRepository? _recommendationsRepository;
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
    final water = await _waterRepository?.getTodayWater();
    final safeRecipes =
        await _recommendationsRepository?.getRecommendedRecipes() ?? const [];

    final lower = trimmed.toLowerCase();
    String replyText;
    String? suggestedId;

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
      final suggested = _messages
          .map((m) => m.suggestedRecipeId)
          .whereType<String>()
          .toSet();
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
          : ' (verified free of ${profile.activeAllergies.join(', ')})';
      replyText =
          'With $remainingKcal kcal and $remainingProtein g protein remaining today, try "${pick.title}" (${pick.calories} kcal, ${pick.protein} protein)$allergyNote.';
    } else {
      replyText =
          'Today you are at $consumedKcal / ${targets.calories} kcal ($consumedProtein g / ${targets.proteinGrams} g protein). You have $remainingKcal kcal remaining for your ${profile.goal?.toLowerCase() ?? 'nutrition'} target.';
    }

    final assistantMessage = AiChatMessage(
      id: 'msg_a_${DateTime.now().microsecondsSinceEpoch}',
      sender: AiChatSender.assistant,
      text: replyText,
      timestamp: DateTime.now(),
      suggestedRecipeId: suggestedId,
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

  String? get _lastSuggestedId {
    for (final message in _messages.reversed) {
      final id = message.suggestedRecipeId;
      if (id != null) return id;
    }
    return null;
  }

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
