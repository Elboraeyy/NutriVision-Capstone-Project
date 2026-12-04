import '../../domain/entities/ai_generated_recipe.dart';

/// What the app sends to the AI proxy (the `ai-chat` Edge Function).
///
/// It holds only what the user allowed: the question, the last messages,
/// optional nutrition context, and candidate recipes. It never holds the
/// user's name, email, account id, or photos. `backend/supabase/functions/
/// ai-chat/logic.ts` reads exactly these fields.
class AiChatRequest {
  const AiChatRequest({
    required this.message,
    this.history = const [],
    this.context,
    this.candidates = const [],
  });

  final String message;
  final List<AiHistoryTurn> history;

  /// Null when the user turned "AI context" off.
  final AiNutritionContext? context;

  /// Recipes the assistant may suggest (already safe for the allergies);
  /// empty without [context].
  final List<AiCandidateRecipe> candidates;

  Map<String, Object?> toJson() => {
    'message': message,
    'history': [for (final turn in history) turn.toJson()],
    'context': context?.toJson(),
    'candidates': [for (final recipe in candidates) recipe.toJson()],
  };
}

class AiHistoryTurn {
  const AiHistoryTurn({required this.fromUser, required this.text});

  final bool fromUser;
  final String text;

  Map<String, Object?> toJson() => {
    'role': fromUser ? 'user' : 'assistant',
    'text': text,
  };
}

class AiNutritionContext {
  const AiNutritionContext({
    this.localTime,
    this.mealSlot,
    this.goal,
    this.dietaryPreferences = const [],
    this.allergies = const [],
    required this.targets,
    required this.today,
  });

  /// The user's local time, "HH:MM", so answers fit the hour.
  final String? localTime;

  /// The next meal by the order of what was eaten: Breakfast, Lunch,
  /// Dinner, or Snack.
  final String? mealSlot;
  final String? goal;
  final List<String> dietaryPreferences;
  final List<String> allergies;

  /// `calories`, `proteinGrams`, `carbsGrams`, `fatGrams`, `waterMl`.
  final Map<String, int> targets;

  /// `consumedKcal`, `consumedProtein`, `remainingKcal`, `remainingProtein`,
  /// `consumedCarbs`, `remainingCarbs`, `consumedFat`, `remainingFat`,
  /// `waterMl`.
  final Map<String, int> today;

  Map<String, Object?> toJson() => {
    'localTime': localTime,
    'mealSlot': mealSlot,
    'goal': goal,
    'dietaryPreferences': dietaryPreferences,
    'allergies': allergies,
    'targets': targets,
    'today': today,
  };
}

class AiCandidateRecipe {
  const AiCandidateRecipe({
    required this.id,
    required this.title,
    required this.calories,
    required this.protein,
    this.carbs = '',
    this.fat = '',
    this.mealTypes = const [],
  });

  final String id;
  final String title;
  final int calories;
  final String protein;
  final String carbs;
  final String fat;

  /// For example `lunch`, `dinner`; empty when the catalog does not say.
  final List<String> mealTypes;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'calories': calories,
    'protein': protein,
    'carbs': carbs,
    'fat': fat,
    'mealTypes': mealTypes,
  };
}

/// A reply from the AI proxy.
class AiRemoteReply {
  const AiRemoteReply({
    required this.text,
    this.recipeIds = const [],
    this.generatedRecipes = const [],
  });

  final String text;

  /// Recipes the AI wrote itself (complete, estimated values), at most two.
  final List<AiGeneratedRecipe> generatedRecipes;

  /// The candidate recipes the reply recommends, in order.
  final List<String> recipeIds;
}
