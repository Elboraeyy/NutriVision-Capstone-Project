/// One day of water in Firestore: `users/{uid}/waterDays/{yyyy-MM-dd}`.
///
/// Each day keeps its own goal, so past days are a history. `consumedMl` is
/// added with an increment, so additions from several devices add up.
abstract final class WaterDayDocument {
  /// The subcollection under `users/{uid}`.
  static const collection = 'waterDays';

  static const dateField = 'date';
  static const consumedField = 'consumedMl';
  static const goalField = 'goalMl';
  static const updatedAtField = 'updatedAt';

  /// Every field the app writes. `firestore.rules` allows exactly these.
  static const fields = {dateField, consumedField, goalField, updatedAtField};

  /// Rule limits: a day's total and its goal.
  static const maxConsumedMl = 50000;
  static const minGoalMl = 1;
  static const maxGoalMl = 20000;

  /// The goal clamped to the rules' range.
  static int goalWithinRules(int goalMl) => goalMl.clamp(minGoalMl, maxGoalMl);

  /// The fields of a write to the day [date]. [consumed] is either a value or
  /// the data source's increment sentinel; [serverTimestamp] is its server
  /// timestamp sentinel. The goal is always included, because creating the
  /// day requires it.
  static Map<String, Object> payload({
    required String date,
    required int goalMl,
    required Object consumed,
    required Object serverTimestamp,
  }) => {
    dateField: date,
    goalField: goalWithinRules(goalMl),
    consumedField: consumed,
    updatedAtField: serverTimestamp,
  };
}
