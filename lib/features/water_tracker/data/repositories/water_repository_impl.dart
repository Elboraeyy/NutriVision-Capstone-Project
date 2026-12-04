import 'dart:async';

import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../onboarding/domain/repositories/onboarding_repository.dart';
import '../../domain/entities/water_intake.dart';
import '../../domain/repositories/water_repository.dart';
import '../datasources/water_local_data_source.dart';

/// Water tracking for the signed-in account.
///
/// Every operation fixes its account when it starts ([_WaterSession]): all of
/// its reads and writes use that account's storage scope, and a result
/// produced for an account that is no longer signed in is never returned or
/// applied to the new account.
///
/// Today's day of the signed-in account is followed on the server, so a
/// change made on another device is announced on [changes].
class WaterRepositoryImpl implements WaterRepository {
  WaterRepositoryImpl(
    this._localDataSource, {
    AuthRepository? authRepository,
    OnboardingRepository? onboardingRepository,
  }) : _authRepository = authRepository,
       _onboardingRepository = onboardingRepository {
    _authSub = authRepository?.userChanges.listen((_) {
      _generation++;
      _stopWatching();
      unawaited(_syncGoalFromProfile(notifyWithoutChange: true));
    });
    // The event's profile may already belong to a previous account when it
    // arrives, so the goal is read again for the current session.
    _onboardingSub = onboardingRepository?.profileChanges.listen((_) {
      unawaited(_syncGoalFromProfile(notifyWithoutChange: false));
    });
  }

  final WaterLocalDataSource _localDataSource;
  final AuthRepository? _authRepository;
  final OnboardingRepository? _onboardingRepository;
  StreamSubscription<dynamic>? _authSub;
  StreamSubscription<dynamic>? _onboardingSub;
  final StreamController<void> _changesController =
      StreamController<void>.broadcast();

  /// Incremented on every account change event.
  int _generation = 0;

  /// The day followed on the server ([_follow]) and its last known values.
  StreamSubscription<WaterIntake>? _daySub;
  String? _followedScope;
  String? _followedDate;
  WaterIntake? _known;

  @override
  Stream<void> get changes => _changesController.stream;

  _WaterSession _startSession() => _WaterSession(
    accountId: _currentAccountId,
    generation: _generation,
    scope: _localDataSource.currentScope(),
  );

  String get _currentAccountId => _authRepository?.currentScopeId ?? 'guest';

  bool _isCurrent(_WaterSession session) =>
      session.accountId == _currentAccountId &&
      session.generation == _generation;

  void _notify() {
    if (!_changesController.isClosed) _changesController.add(null);
  }

  /// Follows the day of [day] on the server for [session]'s account, so a
  /// change made on another device is announced on [changes] while the
  /// Water screen or Home is open. [day] is the latest value this device
  /// knows; a server value equal to it (such as the confirmation of this
  /// device's own write) is not announced.
  void _follow(_WaterSession session, WaterIntake day) {
    if (!_isCurrent(session)) return;
    _known = day;
    if (_daySub != null &&
        _followedScope == session.scope &&
        _followedDate == day.date) {
      return;
    }
    _stopWatching();
    _followedScope = session.scope;
    _followedDate = day.date;
    _daySub = _localDataSource
        .watchDay(scope: session.scope, date: day.date)
        .listen(
          (remote) {
            if (!_isCurrent(session)) return;
            final known = _known;
            if (known != null &&
                known.consumedMl == remote.consumedMl &&
                known.goalMl == remote.goalMl) {
              return;
            }
            _known = remote;
            _notify();
          },
          // A failed listener (for example rejected while signing out)
          // only stops live updates; reads keep working.
          onError: (Object _) {},
        );
  }

  void _stopWatching() {
    _daySub?.cancel();
    _daySub = null;
    _followedScope = null;
    _followedDate = null;
    _known = null;
  }

  /// The water target of [session]'s onboarding profile, or null when there
  /// is no profile source or the account changed while the profile loaded
  /// (the profile then belongs to another account and must not be used).
  Future<({bool valid, int? target})> _profileWaterTarget(
    _WaterSession session,
  ) async {
    final onboarding = _onboardingRepository;
    if (onboarding == null) return (valid: true, target: null);
    await onboarding.initialize();
    // Read synchronously right after the check: no other account's profile
    // can be loaded in between.
    if (!_isCurrent(session)) return (valid: false, target: null);
    return (valid: true, target: onboarding.effectiveTargets.waterMl);
  }

  /// Applies the signed-in account's water target to that account only.
  Future<void> _syncGoalFromProfile({required bool notifyWithoutChange}) async {
    final session = _startSession();
    final profile = await _profileWaterTarget(session);
    // A newer session runs its own sync.
    if (!profile.valid) return;
    final target = profile.target;
    if (target != null && target > 0) {
      final updated = await _localDataSource.setGoal(
        target,
        scope: session.scope,
      );
      _follow(session, updated);
      _notify();
    } else if (notifyWithoutChange) {
      _notify();
    }
  }

  @override
  Future<WaterIntake> getTodayWater() async {
    while (true) {
      final session = _startSession();
      final profile = await _profileWaterTarget(session);
      if (!profile.valid) continue;
      final target = profile.target;
      var current = await _localDataSource.getTodayWater(scope: session.scope);
      if (target != null && target > 0 && current.goalMl != target) {
        current = await _localDataSource.setGoal(target, scope: session.scope);
      }
      // The writes above stayed on the session's account; its result is
      // returned only while that account is still signed in.
      if (_isCurrent(session)) {
        _follow(session, current);
        return current;
      }
    }
  }

  @override
  Future<WaterIntake> addWater(int amountMl) =>
      _write((scope) => _localDataSource.addWater(amountMl, scope: scope));

  @override
  Future<WaterIntake> setGoal(int goalMl) =>
      _write((scope) => _localDataSource.setGoal(goalMl, scope: scope));

  @override
  Future<WaterIntake> resetTodayWater() =>
      _write((scope) => _localDataSource.resetTodayWater(scope: scope));

  /// Runs a user write on the account signed in when it started. If the
  /// account changed meanwhile, returns the new account's own data instead of
  /// the previous account's result.
  Future<WaterIntake> _write(
    Future<WaterIntake> Function(String scope) write,
  ) async {
    final session = _startSession();
    final updated = await write(session.scope);
    _follow(session, updated);
    _notify();
    if (!_isCurrent(session)) return getTodayWater();
    return updated;
  }

  void dispose() {
    _stopWatching();
    _authSub?.cancel();
    _onboardingSub?.cancel();
    _changesController.close();
  }
}

/// The account an operation belongs to, fixed when the operation starts.
class _WaterSession {
  const _WaterSession({
    required this.accountId,
    required this.generation,
    required this.scope,
  });

  final String accountId;
  final int generation;

  /// The data source's storage scope for [accountId].
  final String scope;
}
