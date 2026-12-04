import 'dart:async';
import 'dart:convert';

import '../../../../core/storage/local_key_value_store.dart';
import '../../../../core/storage/user_scope_gate.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../domain/entities/nutrition_targets.dart';
import '../../domain/entities/onboarding_profile.dart';
import '../../domain/repositories/onboarding_repository.dart';
import '../datasources/onboarding_remote_data_source.dart';
import '../models/onboarding_preferences_section.dart';

/// Persistent implementation of [OnboardingRepository].
///
/// The profile comes from [remote] (Firestore `preferences/current`, section
/// `onboarding`; per account and synced across devices) when it is given;
/// otherwise it is stored in [store] on this device. Without a signed-in
/// account, a profile with a remote source stays in memory only. With no
/// store and no remote it works purely in memory (tests).
class InMemoryOnboardingRepository implements OnboardingRepository {
  InMemoryOnboardingRepository({
    LocalKeyValueStore? store,
    AuthRepository? authRepository,
    OnboardingRemoteDataSource? remote,
    this.firstSnapshotTimeout = const Duration(seconds: 8),
  }) : _store = store,
       _authRepository = authRepository,
       _remote = remote {
    _authSub = _authRepository?.userChanges.listen((_) {
      unawaited(reloadForCurrentUser(notify: true));
    });
  }

  static const _storageKeySuffix = 'onboarding_profile_v1';
  static const _guestScope = 'guest';

  final LocalKeyValueStore? _store;
  final AuthRepository? _authRepository;
  final OnboardingRemoteDataSource? _remote;

  /// Longest wait for a trustworthy remote answer (a stored profile, or the
  /// server saying there is none). After it the profile is unavailable
  /// until Firestore answers.
  final Duration firstSnapshotTimeout;

  StreamSubscription<dynamic>? _authSub;
  StreamSubscription<OnboardingSnapshot>? _remoteSub;
  late final UserScopeGate _gate = UserScopeGate(
    () => _authRepository?.currentScopeId ?? _guestScope,
  );

  OnboardingProfile _profile = const OnboardingProfile();
  bool _available = true;
  final StreamController<OnboardingProfile> _profileController =
      StreamController<OnboardingProfile>.broadcast();

  static String _storageKeyFor(String scope) => 'u:$scope:$_storageKeySuffix';

  @override
  OnboardingProfile get draft => _profile;

  @override
  NutritionTargets get effectiveTargets => _profile.effectiveTargets;

  @override
  Stream<OnboardingProfile> get profileChanges => _profileController.stream;

  @override
  bool get isProfileAvailable => _available;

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
    if (_remote != null) return _watchRemote(scope);
    final store = _store;
    if (store == null) return () {};
    final raw = await store.getString(_storageKeyFor(scope));
    final decoded = SharedPreferencesKeyValueStore.tryDecodeMap(raw);
    return () {
      _available = true;
      _profile = decoded != null
          ? OnboardingProfile.fromJson(decoded)
          : const OnboardingProfile();
    };
  }

  /// Follows [scope]'s profile in Firestore, replacing any previous
  /// account's subscription. Resolves once the answer can be trusted (a
  /// stored profile, or the server confirming there is none) or after
  /// [firstSnapshotTimeout], when the profile is marked unavailable. Later
  /// answers, such as edits on another device, are applied while [scope] is
  /// still loaded.
  Future<void Function()> _watchRemote(String scope) async {
    final remote = _remote!;
    await _remoteSub?.cancel();
    _remoteSub = null;
    if (scope == _guestScope) {
      return () {
        _available = true;
        _profile = const OnboardingProfile();
      };
    }

    OnboardingSnapshot? confirmed;
    final first = Completer<void>();
    _remoteSub = remote
        .watchOnboarding(scope)
        .listen(
          (snapshot) {
            // An empty cache is not an answer: wait for the server.
            if (!snapshot.isConfirmed) return;
            confirmed = snapshot;
            if (!first.isCompleted) first.complete();
            // Once loaded (also after a timeout), apply answers directly.
            if (_gate.loadedScope == scope) _applyRemote(snapshot);
          },
          // A rejected listen (for example rules not deployed) leaves the
          // profile unavailable; loading still completes.
          onError: (Object _) {
            if (!first.isCompleted) first.complete();
          },
        );
    await first.future.timeout(firstSnapshotTimeout, onTimeout: () {});
    final answer = confirmed;
    return () {
      _available = answer != null;
      _profile = answer == null
          ? const OnboardingProfile()
          : OnboardingPreferencesSection.fromFirestore(answer.section);
    };
  }

  /// Applies a later remote answer, skipping one that only echoes this
  /// device's own write.
  void _applyRemote(OnboardingSnapshot snapshot) {
    final profile = OnboardingPreferencesSection.fromFirestore(
      snapshot.section,
    );
    final unchanged =
        _available &&
        jsonEncode(profile.toJson()) == jsonEncode(_profile.toJson());
    _available = true;
    _profile = profile;
    if (!unchanged) _emit();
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
    if (_remote != null) {
      await _persist(scope, _profile);
    } else {
      await _store?.remove(_storageKeyFor(scope));
    }
    _emit();
  }

  /// Saves [profile] for [scope]: locally, or in Firestore without waiting
  /// for the server (it is sent when online; a rejected write is rolled
  /// back by Firestore and the subscription restores the stored profile).
  Future<void> _persist(String scope, OnboardingProfile profile) async {
    final remote = _remote;
    if (remote != null) {
      // Saving makes this device's profile the known one.
      _available = true;
      if (scope == _guestScope) return;
      unawaited(
        remote.saveOnboarding(scope, profile).catchError((Object _) {}),
      );
      return;
    }
    final store = _store;
    if (store == null) return;
    await store.setString(_storageKeyFor(scope), jsonEncode(profile.toJson()));
  }

  void dispose() {
    _authSub?.cancel();
    _remoteSub?.cancel();
    _profileController.close();
  }
}
