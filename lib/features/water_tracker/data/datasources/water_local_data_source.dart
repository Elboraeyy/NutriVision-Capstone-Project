import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/water_intake_model.dart';

abstract interface class WaterLocalDataSource {
  Future<WaterIntakeModel> getTodayWater();
  Future<WaterIntakeModel> addWater(int amountMl);
  Future<WaterIntakeModel> setGoal(int goalMl);
  Future<WaterIntakeModel> resetTodayWater();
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

  String _key(String base) {
    final prefix = _keyPrefixResolver?.call() ?? '';
    return prefix.isEmpty ? base : '$prefix$base';
  }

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

  @override
  Future<WaterIntakeModel> getTodayWater() async {
    final today = _getTodayDate();
    final dateKey = _key(_baseDate);
    final consumedKey = _key(_baseConsumedMl);
    final goalKey = _key(_baseGoalMl);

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
  Future<WaterIntakeModel> addWater(int amountMl) async {
    final current = await getTodayWater();
    if (amountMl <= 0) {
      return current;
    }

    final newConsumed = current.consumedMl + amountMl;
    await _setInt(_key(_baseConsumedMl), newConsumed);

    return current.copyWith(consumedMl: newConsumed);
  }

  @override
  Future<WaterIntakeModel> setGoal(int goalMl) async {
    if (goalMl <= 0) {
      return getTodayWater();
    }
    await _setInt(_key(_baseGoalMl), goalMl);
    final current = await getTodayWater();
    return current.copyWith(goalMl: goalMl);
  }

  @override
  Future<WaterIntakeModel> resetTodayWater() async {
    final today = _getTodayDate();
    await _setInt(_key(_baseConsumedMl), 0);
    await _setString(_key(_baseDate), today);
    final goalMl = await _getInt(_key(_baseGoalMl)) ?? defaultGoalMl;
    return WaterIntakeModel(consumedMl: 0, goalMl: goalMl, date: today);
  }
}
