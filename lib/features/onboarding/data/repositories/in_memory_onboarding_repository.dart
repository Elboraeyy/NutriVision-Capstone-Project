import 'dart:async';
import 'dart:convert';

import '../../../../core/storage/local_key_value_store.dart';
import '../../../../core/storage/user_scope_gate.dart';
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
  late final UserScopeGate _gate = UserScopeGate(
    () => _authRepository?.currentScopeId ?? 'guest',
  );

  OnboardingProfile _profile = const OnboardingProfile();
  final StreamController<OnboardingProfile> _profileController =
      StreamController<OnboardingProfile>.broadcast();

  static String _storageKeyFor(String scope) => 'u:$scope:$_storageKeySuffix';

  @override
  OnboardingProfile get draft => _profile;

  @override
  NutritionTargets get effectiveTargets => _profile.effectiveTargets;

  @override
  Stream<OnboardingProfile> get profileChanges => _profileController.stream;

  /// Waits for a reload already in flight (for example right after a sign-in)
  /// so [draft] belongs to the current account when this returns.
  @override
  Future<void> initialize() => _gate.ensureLoaded(_load);

  /// Reloads the signed-in account's profile (called on account changes).
  Future<void> reloadForCurrentUser({bool notify = true}) async {
    _gate.invalidate();
    await _gate.ensureLoaded(_load);
    if (notify) _emit();
  }

  Future<void Function()> _load(String scope) async {
    final store = _store;
    if (store == null) return () {};
    final raw = await store.getString(_storageKeyFor(scope));
    final decoded = SharedPreferencesKeyValueStore.tryDecodeMap(raw);
    return () {
      _profile = decoded != null
          ? OnboardingProfile.fromJson(decoded)
          : const OnboardingProfile();
    };
  }

  void _emit() {
    if (!_profileController.isClosed) _profileController.add(_profile);
  }

  @override
  Future<void> saveDraft(OnboardingProfile profile) async {
    final scope = await _gate.ensureLoaded(_load);
    _profile = profile;
    await _persist(scope, profile);
    _emit();
  }

  @override
  Future<void> complete(OnboardingProfile profile) async {
    final scope = await _gate.ensureLoaded(_load);
    _profile = profile.copyWith(isCompleted: true);
    await _persist(scope, _profile);
    _emit();
  }

  @override
  Future<void> reset() async {
    final scope = await _gate.ensureLoaded(_load);
    _profile = const OnboardingProfile();
    final store = _store;
    if (store != null) {
      await store.remove(_storageKeyFor(scope));
    }
    _emit();
  }

  Future<void> _persist(String scope, OnboardingProfile profile) async {
    final store = _store;
    if (store == null) return;
    await store.setString(_storageKeyFor(scope), jsonEncode(profile.toJson()));
  }

  void dispose() {
    _authSub?.cancel();
    _profileController.close();
  }
}
