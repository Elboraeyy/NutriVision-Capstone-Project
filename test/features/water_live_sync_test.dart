import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/features/auth/data/repositories/in_memory_auth_repository.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/repositories/auth_repository.dart';
import 'package:nutrivision_capstone_project/features/water_tracker/data/datasources/water_local_data_source.dart';
import 'package:nutrivision_capstone_project/features/water_tracker/data/models/water_intake_model.dart';
import 'package:nutrivision_capstone_project/features/water_tracker/data/repositories/water_repository_impl.dart';
import 'package:nutrivision_capstone_project/features/water_tracker/domain/usecases/add_water.dart';
import 'package:nutrivision_capstone_project/features/water_tracker/domain/usecases/get_today_water.dart';
import 'package:nutrivision_capstone_project/features/water_tracker/presentation/bloc/water_bloc.dart';

/// Water changes made on another device reach an open Water screen and Home
/// without reopening them (docs/user-data-architecture.md, Phase 5 notes).
void main() {
  late InMemoryAuthRepository auth;
  late _RemoteWaterSource source;
  late WaterRepositoryImpl repository;
  late WaterBloc bloc;
  late int notifications;
  late StreamSubscription<void> changesSub;

  setUp(() async {
    auth = InMemoryAuthRepository();
    source = _RemoteWaterSource(auth);
    repository = WaterRepositoryImpl(source, authRepository: auth);
    notifications = 0;
    changesSub = repository.changes.listen((_) => notifications++);
    bloc = WaterBloc(
      getTodayWater: GetTodayWater(repository),
      addWater: AddWater(repository),
      repository: repository,
    );
    await _signIn(auth, 'a@test.com');
  });

  tearDown(() async {
    await bloc.close();
    await changesSub.cancel();
    repository.dispose();
  });

  Future<void> openWaterScreen() async {
    bloc.add(const WaterTrackerStarted());
    await _settle();
  }

  test('water added on another device updates the open screen', () async {
    await openWaterScreen();
    expect(bloc.state.water.consumedMl, 0);

    source.remoteChange('a@test.com', consumedMl: 500);
    await _settle();

    expect(bloc.state.water.consumedMl, 500);
  });

  test('a goal changed on another device updates the open screen', () async {
    await openWaterScreen();

    source.remoteChange('a@test.com', consumedMl: 0, goalMl: 3000);
    await _settle();

    expect(bloc.state.water.goalMl, 3000);
  });

  test('the server confirming this device\'s write reloads nothing', () async {
    await openWaterScreen();
    bloc.add(const WaterAdded(250));
    await _settle();
    final reads = source.reads;
    final notified = notifications;

    source.confirm('a@test.com');
    await _settle();

    expect(source.reads, reads);
    expect(notifications, notified);
    expect(bloc.state.water.consumedMl, 250);
  });

  test('after an account switch only the new account is followed', () async {
    await openWaterScreen();
    expect(source.watched, {'a@test.com|${source.today}'});

    await _signIn(auth, 'b@test.com');
    await _settle();
    expect(source.watched, {'b@test.com|${source.today}'});

    final notified = notifications;
    source.remoteChange('a@test.com', consumedMl: 900);
    await _settle();
    expect(notifications, notified);
    expect(bloc.state.water.consumedMl, 0);

    source.remoteChange('b@test.com', consumedMl: 300);
    await _settle();
    expect(bloc.state.water.consumedMl, 300);
  });

  test('a new day follows that day\'s document', () async {
    await openWaterScreen();
    final firstDay = source.today;

    source.today = '2026-12-02';
    await repository.getTodayWater();
    await _settle();
    expect(source.watched, {'a@test.com|2026-12-02'});

    source.remoteChange('a@test.com', consumedMl: 700, date: firstDay);
    await _settle();
    expect(bloc.state.water.consumedMl, 0);

    source.remoteChange('a@test.com', consumedMl: 400);
    await _settle();
    expect(bloc.state.water.consumedMl, 400);
  });

  test('device-only storage never reports remote changes', () async {
    final local = SharedPreferencesWaterLocalDataSource();
    expect(await local.watchDay(scope: '', date: '2026-12-01').isEmpty, isTrue);
  });
}

Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<void> _signIn(AuthRepository auth, String email) async {
  await auth.signIn(email: email, password: 'password1');
  await _settle();
}

/// Water days per account and date, like `users/{uid}/waterDays/{date}`.
/// [remoteChange] plays another device's write reaching the server, and
/// [confirm] the server confirming this device's own write.
class _RemoteWaterSource implements WaterLocalDataSource {
  _RemoteWaterSource(this._auth);

  final AuthRepository _auth;
  final Map<String, WaterIntakeModel> _days = {};
  final Map<String, StreamController<WaterIntakeModel>> _watchers = {};

  String today = '2026-12-01';
  int reads = 0;

  /// The `scope|date` days that have a listener now.
  Set<String> get watched => {
    for (final entry in _watchers.entries)
      if (entry.value.hasListener) entry.key,
  };

  static String _key(String scope, String date) => '$scope|$date';

  WaterIntakeModel _today(String scope) =>
      _days[_key(scope, today)] ??
      WaterIntakeModel(consumedMl: 0, goalMl: 2000, date: today);

  WaterIntakeModel _save(String scope, WaterIntakeModel day) =>
      _days[_key(scope, day.date)] = day;

  void remoteChange(
    String scope, {
    required int consumedMl,
    int goalMl = 2000,
    String? date,
  }) {
    final day = WaterIntakeModel(
      consumedMl: consumedMl,
      goalMl: goalMl,
      date: date ?? today,
    );
    _save(scope, day);
    _watchers[_key(scope, day.date)]?.add(day);
  }

  void confirm(String scope) =>
      _watchers[_key(scope, today)]?.add(_today(scope));

  @override
  String currentScope() => _auth.currentScopeId;

  @override
  Future<WaterIntakeModel> getTodayWater({String? scope}) async {
    reads++;
    return _today(scope ?? currentScope());
  }

  @override
  Future<WaterIntakeModel> addWater(int amountMl, {String? scope}) async {
    final s = scope ?? currentScope();
    final day = _today(s);
    return _save(s, day.copyWith(consumedMl: day.consumedMl + amountMl));
  }

  @override
  Future<WaterIntakeModel> setGoal(int goalMl, {String? scope}) async {
    final s = scope ?? currentScope();
    return _save(s, _today(s).copyWith(goalMl: goalMl));
  }

  @override
  Future<WaterIntakeModel> resetTodayWater({String? scope}) async {
    final s = scope ?? currentScope();
    return _save(s, _today(s).copyWith(consumedMl: 0));
  }

  @override
  Stream<WaterIntakeModel> watchDay({
    required String scope,
    required String date,
  }) => _watchers
      .putIfAbsent(
        _key(scope, date),
        () => StreamController<WaterIntakeModel>.broadcast(),
      )
      .stream;
}
