import 'dart:async';
import 'dart:convert';

import '../../../../core/storage/local_key_value_store.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../domain/entities/nutrition_targets.dart';
import '../../domain/entities/onboarding_profile.dart';
import '../../domain/repositories/onboarding_repository.dart';

/// Persistent local implementation of [OnboardingRepository].
///
/// Scopes saved onboarding preferences, optional body metrics, and targets to
/// the active authenticated user when [AuthRepository] and [LocalKeyValueStore]
/// are provided, while supporting zero-dependency in-memory test usage.
class InMemoryOnboardingRepository implements OnboardingRepository {
  InMemoryOnboardingRepository({
    LocalKeyValueStore? store,
    AuthRepository? authRepository,
  }) : _store = store,
       _authRepository = authRepository {
    _authSub = _authRepository?.userChanges.listen((_) {
      unawaited(reloadForCurrentUser(notify: true));
    });
  }

  static const _storageKeySuffix = 'onboarding_profile_v1';

  final LocalKeyValueStore? _store;
  final AuthRepository? _authRepository;
  StreamSubscription<dynamic>? _authSub;
  bool _initialized = false;
  String? _loadedScope;

  OnboardingProfile _profile = const OnboardingProfile();
  final StreamController<OnboardingProfile> _profileController =
      StreamController<OnboardingProfile>.broadcast();

  String get _currentScope => _authRepository?.currentScopeId ?? 'guest';

  String get _storageKey => 'u:$_currentScope:$_storageKeySuffix';

  @override
  OnboardingProfile get draft => _profile;

  @override
  NutritionTargets get effectiveTargets => _profile.effectiveTargets;

  @override
  Stream<OnboardingProfile> get profileChanges => _profileController.stream;

  /// A reload started by a session change and still reading storage.
  Future<void>? _reloading;

  @override
  Future<void> initialize() async {
    // Wait for a reload already in flight (for example right after a
    // sign-in) so [draft] belongs to the current account when this returns.
    final inFlight = _reloading;
    if (inFlight != null) await inFlight;
    final scope = _currentScope;
    if (_initialized && _loadedScope == scope) return;
    await reloadForCurrentUser(notify: false);
  }

  Future<void> reloadForCurrentUser({bool notify = true}) {
    final reload = _reload(notify: notify);
    _reloading = reload;
    return reload.whenComplete(() {
      if (identical(_reloading, reload)) _reloading = null;
    });
  }

  Future<void> _reload({required bool notify}) async {
    final scope = _currentScope;
    _loadedScope = scope;
    _initialized = true;
    final store = _store;
    if (store == null) {
      if (notify && !_profileController.isClosed) {
        _profileController.add(_profile);
      }
      return;
    }

    final raw = await store.getString(_storageKey);
    final decoded = SharedPreferencesKeyValueStore.tryDecodeMap(raw);
    if (decoded != null) {
      _profile = OnboardingProfile.fromJson(decoded);
    } else {
      _profile = const OnboardingProfile();
    }
    if (notify && !_profileController.isClosed) {
      _profileController.add(_profile);
    }
  }

  @override
  Future<void> saveDraft(OnboardingProfile profile) async {
    _profile = profile;
    await _persist(profile);
    _profileController.add(_profile);
  }

  @override
  Future<void> complete(OnboardingProfile profile) async {
    _profile = profile.copyWith(isCompleted: true);
    await _persist(_profile);
    _profileController.add(_profile);
  }

  @override
  Future<void> reset() async {
    _profile = const OnboardingProfile();
    final store = _store;
    if (store != null) {
      await store.remove(_storageKey);
    }
    _profileController.add(_profile);
  }

  Future<void> _persist(OnboardingProfile profile) async {
    final store = _store;
    if (store == null) return;
    await store.setString(_storageKey, jsonEncode(profile.toJson()));
  }

  void dispose() {
    _authSub?.cancel();
    _profileController.close();
  }
}
