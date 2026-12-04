import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Backend-agnostic key-value persistence contract for data repositories.
abstract interface class LocalKeyValueStore {
  Future<String?> getString(String key);
  Future<void> setString(String key, String value);
  Future<bool?> getBool(String key);
  Future<void> setBool(String key, bool value);
  Future<int?> getInt(String key);
  Future<void> setInt(String key, int value);
  Future<void> remove(String key);
  Future<Set<String>> getKeys();
}

/// Pure in-memory implementation of [LocalKeyValueStore] ideal for tests.
class InMemoryKeyValueStore implements LocalKeyValueStore {
  final Map<String, Object> _data = {};

  @override
  Future<String?> getString(String key) async {
    final value = _data[key];
    return value is String ? value : null;
  }

  @override
  Future<void> setString(String key, String value) async {
    _data[key] = value;
  }

  @override
  Future<bool?> getBool(String key) async {
    final value = _data[key];
    return value is bool ? value : null;
  }

  @override
  Future<void> setBool(String key, bool value) async {
    _data[key] = value;
  }

  @override
  Future<int?> getInt(String key) async {
    final value = _data[key];
    return value is int ? value : null;
  }

  @override
  Future<void> setInt(String key, int value) async {
    _data[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    _data.remove(key);
  }

  @override
  Future<Set<String>> getKeys() async => _data.keys.toSet();
}

/// Safe [SharedPreferences]-backed implementation of [LocalKeyValueStore].
///
/// Falls back gracefully when platform plugins are unavailable in isolated
/// unit tests without throwing unhandled platform exceptions.
class SharedPreferencesKeyValueStore implements LocalKeyValueStore {
  SharedPreferencesKeyValueStore([SharedPreferences? preferences])
    : _preferences = preferences;

  SharedPreferences? _preferences;
  final Map<String, Object> _memoryFallback = {};

  Future<SharedPreferences?> _loadPrefs() async {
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

  @override
  Future<String?> getString(String key) async {
    final prefs = await _loadPrefs();
    if (prefs != null) return prefs.getString(key);
    final value = _memoryFallback[key];
    return value is String ? value : null;
  }

  @override
  Future<void> setString(String key, String value) async {
    _memoryFallback[key] = value;
    final prefs = await _loadPrefs();
    await prefs?.setString(key, value);
  }

  @override
  Future<bool?> getBool(String key) async {
    final prefs = await _loadPrefs();
    if (prefs != null) return prefs.getBool(key);
    final value = _memoryFallback[key];
    return value is bool ? value : null;
  }

  @override
  Future<void> setBool(String key, bool value) async {
    _memoryFallback[key] = value;
    final prefs = await _loadPrefs();
    await prefs?.setBool(key, value);
  }

  @override
  Future<int?> getInt(String key) async {
    final prefs = await _loadPrefs();
    if (prefs != null) return prefs.getInt(key);
    final value = _memoryFallback[key];
    return value is int ? value : null;
  }

  @override
  Future<void> setInt(String key, int value) async {
    _memoryFallback[key] = value;
    final prefs = await _loadPrefs();
    await prefs?.setInt(key, value);
  }

  @override
  Future<void> remove(String key) async {
    _memoryFallback.remove(key);
    final prefs = await _loadPrefs();
    await prefs?.remove(key);
  }

  @override
  Future<Set<String>> getKeys() async {
    final prefs = await _loadPrefs();
    if (prefs != null) return prefs.getKeys();
    return _memoryFallback.keys.toSet();
  }

  /// Helper to safely decode a JSON object map from a stored string.
  static Map<String, dynamic>? tryDecodeMap(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  /// Helper to safely decode a JSON list from a stored string.
  static List<dynamic>? tryDecodeList(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is List<dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }
}
