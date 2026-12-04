import 'dart:async';
import 'dart:convert';

import '../../../../core/storage/account_local_data.dart';
import '../../../../core/storage/local_key_value_store.dart';
import '../../../../core/storage/user_scope_gate.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../meals/domain/repositories/meals_repository.dart';
import '../../../onboarding/domain/repositories/onboarding_repository.dart';
import '../../../recommendations/domain/repositories/recommendations_repository.dart';
import '../../../water_tracker/domain/repositories/water_repository.dart';
import '../../domain/entities/profile_settings.dart';
import '../../domain/repositories/profile_repository.dart';
import '../datasources/account_data_remote_data_source.dart';
import '../datasources/profile_settings_remote_data_source.dart';
import '../models/settings_preferences_section.dart';

/// Persistent implementation of [ProfileRepository] scoped per user.
///
/// Settings come from [settingsRemote] (Firestore `preferences/current`,
/// section `settings`; per account and synced across devices) when it is
/// given; otherwise they are stored in [store] on this device. With a remote
/// source, the device-only `pushPermissionStatus` is kept in [store] under
/// a device-wide key, and settings without a signed-in account stay in
/// memory only.
class InMemoryProfileRepository implements ProfileRepository {
  InMemoryProfileRepository({
    LocalKeyValueStore? store,
    AuthRepository? authRepository,
    OnboardingRepository? onboardingRepository,
    MealsRepository? mealsRepository,
    WaterRepository? waterRepository,
    RecommendationsRepository? recommendationsRepository,
    ProfileSettingsRemoteDataSource? settingsRemote,
    AccountDataRemoteDataSource? accountDataRemote,
    this.firstSnapshotTimeout = const Duration(seconds: 10),
  }) : _store = store,
       _authRepository = authRepository,
       _onboardingRepository = onboardingRepository,
       _mealsRepository = mealsRepository,
       _waterRepository = waterRepository,
       _recommendationsRepository = recommendationsRepository,
       _settingsRemote = settingsRemote,
       _accountDataRemote = accountDataRemote {
    _authSub = _authRepository?.userChanges.listen((_) {
      unawaited(_reloadFromStore());
    });
  }

  static const _storagePrefix = 'profile_settings_v1';

  final LocalKeyValueStore? _store;
  final AuthRepository? _authRepository;
  final OnboardingRepository? _onboardingRepository;
  final MealsRepository? _mealsRepository;
  final WaterRepository? _waterRepository;
  final RecommendationsRepository? _recommendationsRepository;
  final ProfileSettingsRemoteDataSource? _settingsRemote;

  /// All of the account's cloud data, for export and account deletion.
  final AccountDataRemoteDataSource? _accountDataRemote;

  /// Longest wait for the first remote settings of an account; after it the
  /// defaults are used until Firestore answers.
  final Duration firstSnapshotTimeout;

  final StreamController<ProfileSettings> _changesController =
      StreamController<ProfileSettings>.broadcast();

  static const _guestScope = 'guest';

  StreamSubscription<dynamic>? _authSub;
  StreamSubscription<Object?>? _remoteSub;
  ProfileSettings _settings = const ProfileSettings();
  late final UserScopeGate _gate = UserScopeGate(
    () => _authRepository?.currentScopeId ?? 'guest',
  );

  static String _keyFor(String scope) => '${_storagePrefix}_$scope';

  @override
  Stream<ProfileSettings> get changes => _changesController.stream;

  @override
  Future<void> initialize() => _ready();

  /// Ensures [_settings] belongs to the signed-in account (waiting for a
  /// reload in flight) and returns its scope.
  Future<String> _ready() => _gate.ensureLoaded(_load);

  Future<void Function()> _load(String scope) async {
    if (_settingsRemote != null) return _watchRemote(scope);
    final raw = SharedPreferencesKeyValueStore.tryDecodeMap(
      await _store?.getString(_keyFor(scope)),
    );
    return () {
      _settings = raw != null
          ? ProfileSettings.fromJson(raw)
          : const ProfileSettings();
    };
  }

  Future<String> _devicePushStatus() async =>
      await _store?.getString(SettingsPreferencesSection.pushPermissionKey) ??
      const ProfileSettings().pushPermissionStatus;

  /// Follows [scope]'s settings in Firestore, replacing any previous
  /// account's subscription. Resolves with the first value (cached or from
  /// the server, or defaults after [firstSnapshotTimeout]); later values,
  /// such as edits on another device, are applied while [scope] is still
  /// loaded.
  Future<void Function()> _watchRemote(String scope) async {
    final remote = _settingsRemote!;
    await _remoteSub?.cancel();
    _remoteSub = null;
    final push = await _devicePushStatus();
    if (scope == _guestScope) {
      return () => _settings = ProfileSettings(pushPermissionStatus: push);
    }

    Object? latest;
    final first = Completer<void>();
    _remoteSub = remote
        .watchSettings(scope)
        .listen(
          (section) {
            latest = section;
            if (!first.isCompleted) first.complete();
            // Once loaded (also after a timeout), apply values directly.
            if (_gate.loadedScope == scope) _applyRemote(section);
          },
          // A rejected listen (for example rules not deployed) keeps the
          // defaults; loading still completes.
          onError: (Object _) {
            if (!first.isCompleted) first.complete();
          },
        );
    await first.future.timeout(firstSnapshotTimeout, onTimeout: () {});
    return () => _settings = SettingsPreferencesSection.fromFirestore(
      latest,
      pushPermissionStatus: push,
    );
  }

  /// Applies a later remote value, skipping one that only echoes this
  /// device's own write.
  void _applyRemote(Object? section) {
    final settings = SettingsPreferencesSection.fromFirestore(
      section,
      pushPermissionStatus: _settings.pushPermissionStatus,
    );
    if (jsonEncode(settings.toJson()) == jsonEncode(_settings.toJson())) {
      return;
    }
    _settings = settings;
    if (!_changesController.isClosed) _changesController.add(_settings);
  }

  Future<void> _reloadFromStore() async {
    _gate.invalidate();
    await initialize();
    if (!_changesController.isClosed) {
      _changesController.add(_settings);
    }
  }

  @override
  Future<ProfileSettings> getSettings() async {
    await initialize();
    return _settings;
  }

  @override
  Future<void> saveSettings(ProfileSettings settings) async {
    final scope = await _ready();
    _settings = settings;
    final remote = _settingsRemote;
    if (remote == null) {
      await _store?.setString(_keyFor(scope), jsonEncode(_settings.toJson()));
    } else {
      // Synced settings go to Firestore without waiting for the server (sent
      // when online; a rejected write is rolled back by Firestore and the
      // subscription restores the stored settings). The OS notification
      // permission belongs to this device, not the account.
      if (scope != _guestScope) {
        unawaited(
          remote.saveSettings(scope, settings).catchError((Object _) {}),
        );
      }
      await _store?.setString(
        SettingsPreferencesSection.pushPermissionKey,
        settings.pushPermissionStatus,
      );
    }
    if (!_changesController.isClosed) {
      _changesController.add(_settings);
    }
  }

  @override
  Future<Map<String, dynamic>> exportUserData() async {
    await initialize();
    final user = _authRepository?.currentUser;
    final profile = _onboardingRepository?.draft;
    final targets = _onboardingRepository?.effectiveTargets;
    final meals = await _mealsRepository?.getRecentMeals() ?? const [];
    final water = await _waterRepository?.getTodayWater();
    final savedRecipes =
        await _recommendationsRepository?.getSavedRecipes() ?? const [];

    final scope = _authRepository?.currentScopeId ?? _guestScope;
    final accountRemote = _accountDataRemote;
    return {
      'exportedAt': DateTime.now().toIso8601String(),
      'user': user == null
          ? null
          : {'id': user.id, 'name': user.name, 'email': user.email},
      'profile': profile?.toJson(),
      'targets': targets?.toJson(),
      'settings': _settings.toJson(),
      'todayWaterMl': water?.consumedMl ?? 0,
      'loggedMealsCount': meals.length,
      'loggedMeals': meals.map((m) => m.toJson()).toList(growable: false),
      'savedRecipesCount': savedRecipes.length,
      // Everything stored for the account in the cloud (all meals, every
      // water day, saved recipes, favorites, preferences).
      if (accountRemote != null && scope != _guestScope)
        'cloudData': await accountRemote.exportAll(scope),
      // Kept only on this device.
      'aiChat': await _localJson('ai_chat_v1_$scope'),
      'mealPlansOnDevice': await _localJson('meal_plans_v1_$scope'),
    };
  }

  Future<Object?> _localJson(String key) async {
    final raw = await _store?.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }

  /// Device-wide marker of an account deletion that has not finished.
  static const pendingDeletionKey = 'account.pending_deletion_uid';

  @override
  Future<void> deleteAllUserData() async {
    final scope = _authRepository?.currentScopeId ?? _guestScope;
    if (scope == _guestScope) return;
    await _store?.setString(pendingDeletionKey, scope);
    // Stop following the account's settings before they disappear.
    await _remoteSub?.cancel();
    _remoteSub = null;
    await _accountDataRemote?.deleteAll(scope);
    final store = _store;
    if (store != null) await AccountLocalData.remove(store, scope);
  }

  @override
  Future<String?> pendingAccountDeletion() async =>
      _store?.getString(pendingDeletionKey);

  @override
  Future<void> clearPendingAccountDeletion() async =>
      _store?.remove(pendingDeletionKey);

  @override
  Future<void> clearAllUserLogs() async {
    await initialize();
    final scope = _authRepository?.currentScopeId ?? _guestScope;
    final accountRemote = _accountDataRemote;
    if (accountRemote != null && scope != _guestScope) {
      // Every meal and water day in the cloud, not only the recent meals the
      // app follows. The followed lists update from Firestore. Throws when
      // offline, so nothing is reported as cleared that was not.
      await accountRemote.deleteLogs(scope);
    } else {
      final meals = await _mealsRepository?.getRecentMeals() ?? const [];
      for (final meal in meals) {
        await _mealsRepository?.deleteMeal(meal.id);
      }
    }
    // Shows today's water as zero (and notifies the water screen).
    await _waterRepository?.resetTodayWater();
  }

  void dispose() {
    _authSub?.cancel();
    _remoteSub?.cancel();
    _changesController.close();
  }
}
