import 'dart:async';
import 'dart:convert';

import '../../../../core/storage/local_key_value_store.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../meals/domain/repositories/meals_repository.dart';
import '../../../onboarding/domain/repositories/onboarding_repository.dart';
import '../../../recommendations/domain/repositories/recommendations_repository.dart';
import '../../../water_tracker/domain/repositories/water_repository.dart';
import '../../domain/entities/profile_settings.dart';
import '../../domain/repositories/profile_repository.dart';

/// Persistent local implementation of [ProfileRepository] scoped per user.
class InMemoryProfileRepository implements ProfileRepository {
  InMemoryProfileRepository({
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

  static const _storagePrefix = 'profile_settings_v1';

  final LocalKeyValueStore? _store;
  final AuthRepository? _authRepository;
  final OnboardingRepository? _onboardingRepository;
  final MealsRepository? _mealsRepository;
  final WaterRepository? _waterRepository;
  final RecommendationsRepository? _recommendationsRepository;
  final StreamController<ProfileSettings> _changesController =
      StreamController<ProfileSettings>.broadcast();

  StreamSubscription<dynamic>? _authSub;
  ProfileSettings _settings = const ProfileSettings();
  bool _initialized = false;
  String? _loadedScope;

  String get _scopeKey =>
      '${_storagePrefix}_${_authRepository?.currentScopeId ?? 'guest'}';

  @override
  Stream<ProfileSettings> get changes => _changesController.stream;

  @override
  Future<void> initialize() async {
    final scope = _authRepository?.currentScopeId ?? 'guest';
    if (_initialized && _loadedScope == scope) return;
    _loadedScope = scope;
    final raw = SharedPreferencesKeyValueStore.tryDecodeMap(
      await _store?.getString(_scopeKey),
    );
    _settings = raw != null
        ? ProfileSettings.fromJson(raw)
        : const ProfileSettings();
    _initialized = true;
  }

  Future<void> _reloadFromStore() async {
    _initialized = false;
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
    await initialize();
    _settings = settings;
    await _store?.setString(_scopeKey, jsonEncode(_settings.toJson()));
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
    };
  }

  @override
  Future<void> clearAllUserLogs() async {
    await initialize();
    final meals = await _mealsRepository?.getRecentMeals() ?? const [];
    for (final meal in meals) {
      await _mealsRepository?.deleteMeal(meal.id);
    }
    await _waterRepository?.resetTodayWater();
  }

  void dispose() {
    _authSub?.cancel();
    _changesController.close();
  }
}
