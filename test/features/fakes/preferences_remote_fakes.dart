import 'dart:async';

import 'package:nutrivision_capstone_project/features/onboarding/data/datasources/onboarding_remote_data_source.dart';
import 'package:nutrivision_capstone_project/features/onboarding/data/models/onboarding_preferences_section.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/entities/onboarding_profile.dart';
import 'package:nutrivision_capstone_project/features/profile/data/datasources/profile_settings_remote_data_source.dart';
import 'package:nutrivision_capstone_project/features/profile/data/models/settings_preferences_section.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/entities/profile_settings.dart';

/// Firestore-like `preferences/current` onboarding section for tests.
///
/// Like Firestore, a listener first gets the device cache (an empty cache is
/// not a confirmed answer), then the server's answer while [online]. Local
/// writes reach the cache (and listeners) at once.
class FakeOnboardingRemote implements OnboardingRemoteDataSource {
  FakeOnboardingRemote({this.online = true});

  bool online;
  final Map<String, Object?> _server = {};
  final Map<String, Object?> _cache = {};
  final Map<String, List<StreamController<OnboardingSnapshot>>> _listeners = {};
  final List<String> writes = [];

  /// Stores [profile] on the server, as if saved from another device
  /// earlier. Not in this device's cache.
  void seedServer(String uid, OnboardingProfile profile) =>
      _server[uid] = OnboardingPreferencesSection.toFirestore(profile);

  Object? serverSection(String uid) => _server[uid];

  /// Connects: every listener gets the server's answer.
  void goOnline() {
    online = true;
    for (final uid in _listeners.keys) {
      _confirmFromServer(uid);
    }
  }

  /// Another device saved [profile] while this one is online.
  void otherDevice(String uid, OnboardingProfile profile) {
    seedServer(uid, profile);
    if (online) _confirmFromServer(uid);
  }

  void _confirmFromServer(String uid) {
    _cache[uid] = _server[uid];
    _emit(uid, (section: _server[uid], isConfirmed: true));
  }

  void _emit(String uid, OnboardingSnapshot snapshot) {
    for (final listener in List.of(_listeners[uid] ?? const [])) {
      if (!listener.isClosed) listener.add(snapshot);
    }
  }

  @override
  Stream<OnboardingSnapshot> watchOnboarding(String uid) {
    late final StreamController<OnboardingSnapshot> controller;
    controller = StreamController<OnboardingSnapshot>(
      onListen: () {
        final cached = _cache[uid];
        controller.add((section: cached, isConfirmed: cached != null));
        if (online) _confirmFromServer(uid);
      },
      onCancel: () => _listeners[uid]?.remove(controller),
    );
    _listeners.putIfAbsent(uid, () => []).add(controller);
    return controller.stream;
  }

  @override
  Future<void> saveOnboarding(String uid, OnboardingProfile profile) async {
    writes.add(uid);
    final section = OnboardingPreferencesSection.toFirestore(profile);
    _cache[uid] = section;
    if (online) _server[uid] = section;
    _emit(uid, (section: section, isConfirmed: true));
  }
}

/// Firestore-like `preferences/current` settings section for tests.
class FakeSettingsRemote implements ProfileSettingsRemoteDataSource {
  final Map<String, Object?> _sections = {};
  final Map<String, List<StreamController<Object?>>> _listeners = {};
  final List<String> writes = [];

  Object? sectionOf(String uid) => _sections[uid];

  void otherDevice(String uid, ProfileSettings settings) {
    _sections[uid] = SettingsPreferencesSection.toFirestore(settings);
    _emit(uid);
  }

  void _emit(String uid) {
    for (final listener in List.of(_listeners[uid] ?? const [])) {
      if (!listener.isClosed) listener.add(_sections[uid]);
    }
  }

  @override
  Stream<Object?> watchSettings(String uid) {
    late final StreamController<Object?> controller;
    controller = StreamController<Object?>(
      onListen: () => controller.add(_sections[uid]),
      onCancel: () => _listeners[uid]?.remove(controller),
    );
    _listeners.putIfAbsent(uid, () => []).add(controller);
    return controller.stream;
  }

  @override
  Future<void> saveSettings(String uid, ProfileSettings settings) async {
    writes.add(uid);
    _sections[uid] = SettingsPreferencesSection.toFirestore(settings);
    _emit(uid);
  }
}
