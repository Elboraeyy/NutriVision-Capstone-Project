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
    this.goal,
    this.dietaryPreferences = const [],
    this.allergies = const [],
    required this.targets,
    required this.today,
  });

  final String? goal;
  final List<String> dietaryPreferences;
  final List<String> allergies;

  /// `calories`, `proteinGrams`, `carbsGrams`, `fatGrams`, `waterMl`.
  final Map<String, int> targets;

  /// `consumedKcal`, `consumedProtein`, `remainingKcal`, `remainingProtein`,
  /// `waterMl`.
  final Map<String, int> today;

  Map<String, Object?> toJson() => {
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
  });

  final String id;
  final String title;
  final int calories;
  final String protein;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'calories': calories,
    'protein': protein,
  };
}

/// A reply from the AI proxy.
class AiRemoteReply {
  const AiRemoteReply({required this.text, this.recipeId});

  final String text;
  final String? recipeId;
}
