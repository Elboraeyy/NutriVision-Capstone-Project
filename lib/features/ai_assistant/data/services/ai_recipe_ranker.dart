import '../../../recommendations/domain/entities/recipe.dart';

/// Chooses which catalog recipes the AI may recommend, so the candidates fit
/// the question (a chicken question gets chicken recipes) and the moment (a
/// dinner question gets dinners) instead of being the same few every time.
abstract final class AiRecipeRanker {
  static const slots = ['Breakfast', 'Lunch', 'Dinner', 'Snack'];

  static const _stopWords = {
    'the',
    'and',
    'for',
    'with',
    'what',
    'should',
    'eat',
    'something',
    'want',
    'can',
    'you',
    'could',
    'give',
    'suggest',
    'some',
    'have',
    'please',
    'idea',
    'ideas',
    'meal',
    'meals',
    'recipe',
    'recipes',
    'food',
    'foods',
    'today',
    'tonight',
    'another',
    'different',
    'hungry',
    'make',
    'cook',
    'cooking',
    'good',
    'healthy',
    'that',
    'this',
    'about',
    'any',
    'one',
    'how',
    'whats',
    'what\'s',
    'need',
    'like',
    'just',
    'now',
    'me',
    'my',
    'is',
    'are',
    'to',
    'a',
    'an',
    'of',
    'in',
    'on',
    'it',
    'i',
    'dinner',
    'lunch',
    'breakfast',
    'snack',
    'snacks',
    'supper',
    'brunch',
  };

  /// The meal slot named in [question] (English or Arabic), or null.
  static String? slotFromQuestion(String question) {
    final q = question.toLowerCase();
    bool has(List<String> words) => words.any(q.contains);
    if (has(['breakfast', 'brunch', 'فطار', 'فطور', 'الفطار', 'الفطور'])) {
      return 'Breakfast';
    }
    if (has(['lunch', 'غداء', 'غدا', 'الغداء'])) return 'Lunch';
    if (has(['dinner', 'supper', 'عشاء', 'العشاء'])) return 'Dinner';
    if (has(['snack', 'سناك', 'وجبة خفيفة', 'تسالي'])) return 'Snack';
    return null;
  }

  /// The slot for the hour of [time]; late nights and early mornings are
  /// "Late night", which suggests something light.
  static String slotForTime(DateTime time) {
    final hour = time.hour;
    if (hour >= 5 && hour < 11) return 'Breakfast';
    if (hour >= 11 && hour < 16) return 'Lunch';
    if (hour >= 16 && hour < 22) return 'Dinner';
    return 'Late night';
  }

  /// The meal types of recipes that suit [slot] ("Late night" suits snacks).
  static String recipeSlotFor(String slot) =>
      slot == 'Late night' ? 'Snack' : slot;

  /// Words of [question] worth matching against recipes.
  static Set<String> keywords(String question) => {
    for (final match in RegExp(
      r"[a-z0-9']+",
    ).allMatches(question.toLowerCase()))
      if (match.group(0)!.length >= 3 && !_stopWords.contains(match.group(0)))
        match.group(0)!,
  };

  /// [recipes] ordered by how well they fit, best first, at most [limit].
  static List<Recipe> rank(
    List<Recipe> recipes, {
    required String question,
    required String slot,
    required int remainingKcal,
    int limit = 16,
  }) {
    final words = keywords(question);
    final asked = slotFromQuestion(question);
    final wantedSlot = recipeSlotFor(asked ?? slot).toLowerCase();

    int score(Recipe r) {
      var points = 0;
      final title = r.title.toLowerCase();
      final ingredients = r.ingredients.map((i) => i.name.toLowerCase());
      final tags = [...r.tags, ...r.categories].map((t) => t.toLowerCase());
      for (final word in words) {
        if (title.contains(word)) {
          points += 8;
        } else if (tags.any((t) => t.contains(word))) {
          points += 4;
        } else if (ingredients.any((i) => i.contains(word))) {
          points += 3;
        }
      }
      if (r.mealTypes.any((t) => t.toLowerCase() == wantedSlot)) {
        points += asked != null ? 10 : 5;
      }
      if (remainingKcal > 0) {
        if (r.calories <= remainingKcal) {
          points += 3;
        } else if (r.calories > remainingKcal + 150) {
          points -= 5;
        }
      }
      return points;
    }

    final scored =
        [
          for (var i = 0; i < recipes.length; i++)
            (recipes[i], score(recipes[i]), i),
        ]..sort(
          (a, b) => b.$2 != a.$2 ? b.$2.compareTo(a.$2) : a.$3.compareTo(b.$3),
        );
    return [for (final item in scored.take(limit)) item.$1];
  }
}
