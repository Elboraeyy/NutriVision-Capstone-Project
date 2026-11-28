import 'dart:async';

import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../onboarding/domain/repositories/onboarding_repository.dart';
import '../../domain/entities/water_intake.dart';
import '../../domain/repositories/water_repository.dart';
import '../datasources/water_local_data_source.dart';

class WaterRepositoryImpl implements WaterRepository {
  WaterRepositoryImpl(
    this._localDataSource, {
    AuthRepository? authRepository,
    OnboardingRepository? onboardingRepository,
  }) : _onboardingRepository = onboardingRepository {
    _authSub = authRepository?.userChanges.listen((_) {
      unawaited(_syncFromProfileAndNotify());
    });
    _onboardingSub = onboardingRepository?.profileChanges.listen((profile) {
      unawaited(_applyProfileGoal(profile.effectiveTargets.waterMl));
    });
  }

  final WaterLocalDataSource _localDataSource;
  final OnboardingRepository? _onboardingRepository;
  StreamSubscription<dynamic>? _authSub;
  StreamSubscription<dynamic>? _onboardingSub;
  final StreamController<void> _changesController =
      StreamController<void>.broadcast();

  @override
  Stream<void> get changes => _changesController.stream;

  Future<void> _syncFromProfileAndNotify() async {
    final targetWater = _onboardingRepository?.effectiveTargets.waterMl;
    if (targetWater != null && targetWater > 0) {
      await _localDataSource.setGoal(targetWater);
    }
    _changesController.add(null);
  }

  Future<void> _applyProfileGoal(int goalMl) async {
    if (goalMl <= 0) return;
    await _localDataSource.setGoal(goalMl);
    _changesController.add(null);
  }

  @override
  Future<WaterIntake> getTodayWater() async {
    final current = await _localDataSource.getTodayWater();
    final profileWater = _onboardingRepository?.effectiveTargets.waterMl;
    if (profileWater != null &&
        profileWater > 0 &&
        current.goalMl != profileWater) {
      return _localDataSource.setGoal(profileWater);
    }
    return current;
  }

  @override
  Future<WaterIntake> addWater(int amountMl) async {
    final updated = await _localDataSource.addWater(amountMl);
    _changesController.add(null);
    return updated;
  }

  @override
  Future<WaterIntake> setGoal(int goalMl) async {
    final updated = await _localDataSource.setGoal(goalMl);
    _changesController.add(null);
    return updated;
  }

  @override
  Future<WaterIntake> resetTodayWater() async {
    final updated = await _localDataSource.resetTodayWater();
    _changesController.add(null);
    return updated;
  }

  void dispose() {
    _authSub?.cancel();
    _onboardingSub?.cancel();
    _changesController.close();
  }
}
