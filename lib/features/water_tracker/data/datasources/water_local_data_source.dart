import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/water_intake_model.dart';

/// Daily water storage.
///
/// Every method takes an optional [scope]: the storage scope of the account
/// the operation belongs to, as returned by [currentScope] when the operation
/// started. Passing it keeps reads and writes on that account even if the
/// signed-in account changes while the operation runs. Without it, the
/// current account's scope is resolved once when the method is called.
abstract interface class WaterLocalDataSource {
  /// The storage scope of the account signed in right now.
  String currentScope();

  Future<WaterIntakeModel> getTodayWater({String? scope});
  Future<WaterIntakeModel> addWater(int amountMl, {String? scope});
  Future<WaterIntakeModel> setGoal(int goalMl, {String? scope});
  Future<WaterIntakeModel> resetTodayWater({String? scope});

  /// The values of the day [date] of the account [scope] each time they
  /// change on the server, for example after another device adds water.
  /// This device's own unsent writes are not emitted (they are already
  /// returned by the write methods). Sources without a server never emit.
  Stream<WaterIntakeModel> watchDay({
    required String scope,
    required String date,
  });
}

class SharedPreferencesWaterLocalDataSource implements WaterLocalDataSource {
  SharedPreferencesWaterLocalDataSource([
    SharedPreferences? preferences,
    String Function()? keyPrefixResolver,
  ]) : _preferences = preferences,
       _keyPrefixResolver = keyPrefixResolver;

  SharedPreferences? _preferences;
  final String Function()? _keyPrefixResolver;
  final Map<String, Object> _memoryFallback = {};

  static const _baseConsumedMl = 'water_tracker_consumed_ml';
  static const _baseGoalMl = 'water_tracker_goal_ml';
  static const _baseDate = 'water_tracker_date';
  static const int defaultGoalMl = 2000;

  /// The key prefix of the signed-in account (empty when none is configured).
  @override
  String currentScope() => _keyPrefixResolver?.call() ?? '';

  static String _key(String prefix, String base) =>
      prefix.isEmpty ? base : '$prefix$base';

  Future<SharedPreferences?> _getPrefs() async {
    if (_preferences != null) return _preferences;
    try {
      _preferences = await SharedPreferences.getInstance().timeout(
        const Duration(seconds: 2),
      );
      return _preferences;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _getString(String key) async {
    final prefs = await _getPrefs();
    if (prefs != null) return prefs.getString(key);
    final v = _memoryFallback[key];
    return v is String ? v : null;
  }

  Future<int?> _getInt(String key) async {
    final prefs = await _getPrefs();
    if (prefs != null) return prefs.getInt(key);
    final v = _memoryFallback[key];
    return v is int ? v : null;
  }

  Future<void> _setString(String key, String value) async {
    _memoryFallback[key] = value;
    final prefs = await _getPrefs();
    await prefs?.setString(key, value);
  }

  Future<void> _setInt(String key, int value) async {
    _memoryFallback[key] = value;
    final prefs = await _getPrefs();
    await prefs?.setInt(key, value);
  }

  String _getTodayDate() {
    return DateFormat('yyyy-MM-dd').format(DateTime.now());
  }

  // Each public method fixes the account prefix when it starts, so one
  // operation never reads one account's keys and writes another's after a
  // sign-in change in the middle of it.

  @override
  Future<WaterIntakeModel> getTodayWater({String? scope}) =>
      _todayWater(scope ?? currentScope());

  Future<WaterIntakeModel> _todayWater(String prefix) async {
    final today = _getTodayDate();
    final dateKey = _key(prefix, _baseDate);
    final consumedKey = _key(prefix, _baseConsumedMl);
    final goalKey = _key(prefix, _baseGoalMl);

    final savedDate = await _getString(dateKey);
    final goalMl = await _getInt(goalKey) ?? defaultGoalMl;

    if (savedDate == null || savedDate != today) {
      await _setString(dateKey, today);
      await _setInt(consumedKey, 0);
      return WaterIntakeModel(consumedMl: 0, goalMl: goalMl, date: today);
    }

    final consumedMl = await _getInt(consumedKey) ?? 0;
    return WaterIntakeModel(
      consumedMl: consumedMl,
      goalMl: goalMl,
      date: today,
    );
  }

  @override
  Future<WaterIntakeModel> addWater(int amountMl, {String? scope}) async {
    final prefix = scope ?? currentScope();
    final current = await _todayWater(prefix);
    if (amountMl <= 0) {
      return current;
    }

    final newConsumed = current.consumedMl + amountMl;
    await _setInt(_key(prefix, _baseConsumedMl), newConsumed);

    return current.copyWith(consumedMl: newConsumed);
  }

  @override
  Future<WaterIntakeModel> setGoal(int goalMl, {String? scope}) async {
    final prefix = scope ?? currentScope();
    if (goalMl <= 0) {
      return _todayWater(prefix);
    }
    await _setInt(_key(prefix, _baseGoalMl), goalMl);
    final current = await _todayWater(prefix);
    return current.copyWith(goalMl: goalMl);
  }

  @override
  Future<WaterIntakeModel> resetTodayWater({String? scope}) async {
    final prefix = scope ?? currentScope();
    final today = _getTodayDate();
    await _setInt(_key(prefix, _baseConsumedMl), 0);
    await _setString(_key(prefix, _baseDate), today);
    final goalMl = await _getInt(_key(prefix, _baseGoalMl)) ?? defaultGoalMl;
    return WaterIntakeModel(consumedMl: 0, goalMl: goalMl, date: today);
  }

  /// Device storage only: no other device changes it.
  @override
  Stream<WaterIntakeModel> watchDay({
    required String scope,
    required String date,
  }) => const Stream<WaterIntakeModel>.empty();
}
