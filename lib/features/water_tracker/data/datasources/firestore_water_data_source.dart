import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../models/water_day_document.dart';
import '../models/water_intake_model.dart';
import 'water_local_data_source.dart';

/// Daily water in Firestore (`users/{uid}/waterDays/{yyyy-MM-dd}`), one
/// document per day, so each day keeps its total and goal as a history.
///
/// It implements [WaterLocalDataSource] (the name predates Firestore; the
/// repository depends on that interface). The storage scope is the account
/// id; without a signed-in account the day is kept in memory only.
///
/// Writes are not awaited: the cache updates at once and Firestore sends them
/// when online. Additions use an increment, so several devices add up.
class FirestoreWaterDataSource implements WaterLocalDataSource {
  FirestoreWaterDataSource(
    this._firestore,
    this._currentAccountId, {
    this.readTimeout = const Duration(seconds: 5),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final FirebaseFirestore _firestore;
  final String Function() _currentAccountId;
  final DateTime Function() _clock;

  /// Longest wait for the server before reading the cache.
  final Duration readTimeout;

  static const _guestScope = 'guest';
  static const defaultGoalMl =
      SharedPreferencesWaterLocalDataSource.defaultGoalMl;

  /// Last known goal per account, used when a day is created by an addition.
  final Map<String, int> _lastGoal = {};

  /// Without an account: today's values in memory.
  final Map<String, WaterIntakeModel> _guestDays = {};

  String _today() => DateFormat('yyyy-MM-dd').format(_clock());

  // `users` is the profile collection owned by the auth feature.
  DocumentReference<Map<String, dynamic>> _day(String uid, String date) =>
      _firestore
          .collection('users')
          .doc(uid)
          .collection(WaterDayDocument.collection)
          .doc(date);

  @override
  String currentScope() => _currentAccountId();

  /// Today's values for [uid]: from the server, or from the cache (which
  /// includes this device's unsent writes) when offline; zero when neither
  /// knows the day yet.
  Future<WaterIntakeModel> _read(String uid, String date) async {
    if (uid == _guestScope) {
      return _guestDays[date] ??= WaterIntakeModel(
        consumedMl: 0,
        goalMl: defaultGoalMl,
        date: date,
      );
    }
    Map<String, dynamic>? data;
    try {
      data = (await _day(uid, date).get().timeout(readTimeout)).data();
    } on Object {
      try {
        data = (await _day(
          uid,
          date,
        ).get(const GetOptions(source: Source.cache))).data();
      } on Object {
        data = null;
      }
    }
    return _model(uid, date, data);
  }

  /// The day's values in [data] (null when the day has no document yet).
  WaterIntakeModel _model(String uid, String date, Map<String, dynamic>? data) {
    final goal =
        (data?[WaterDayDocument.goalField] as num?)?.toInt() ??
        _lastGoal[uid] ??
        defaultGoalMl;
    _lastGoal[uid] = goal;
    return WaterIntakeModel(
      consumedMl: (data?[WaterDayDocument.consumedField] as num?)?.toInt() ?? 0,
      goalMl: goal,
      date: date,
    );
  }

  void _write(
    String uid,
    String date, {
    required int goalMl,
    required Object consumed,
  }) {
    _lastGoal[uid] = WaterDayDocument.goalWithinRules(goalMl);
    // Sent when online; a rejected write is rolled back by Firestore.
    unawaited(
      _day(uid, date)
          .set(
            WaterDayDocument.payload(
              date: date,
              goalMl: goalMl,
              consumed: consumed,
              serverTimestamp: FieldValue.serverTimestamp(),
            ),
            SetOptions(merge: true),
          )
          .catchError((Object _) {}),
    );
  }

  /// Snapshots with this device's unsent writes are skipped (the write
  /// methods already returned those values), and so are snapshots whose
  /// values did not change, such as the server confirming this device's
  /// write.
  @override
  Stream<WaterIntakeModel> watchDay({
    required String scope,
    required String date,
  }) {
    if (scope == _guestScope) return const Stream<WaterIntakeModel>.empty();
    return _day(scope, date)
        .snapshots()
        .where((snapshot) => !snapshot.metadata.hasPendingWrites)
        .map((snapshot) => _model(scope, date, snapshot.data()))
        .distinct(
          (a, b) => a.consumedMl == b.consumedMl && a.goalMl == b.goalMl,
        );
  }

  @override
  Future<WaterIntakeModel> getTodayWater({String? scope}) =>
      _read(scope ?? currentScope(), _today());

  @override
  Future<WaterIntakeModel> addWater(int amountMl, {String? scope}) async {
    final uid = scope ?? currentScope();
    final date = _today();
    final current = await _read(uid, date);
    final total = current.consumedMl + amountMl;
    // Nothing to add, or over the rules' daily limit (the write would be
    // rejected and lost).
    if (amountMl <= 0 || total > WaterDayDocument.maxConsumedMl) {
      return current;
    }
    final updated = current.copyWith(consumedMl: total);
    if (uid == _guestScope) {
      _guestDays[date] = updated;
    } else {
      _write(
        uid,
        date,
        goalMl: current.goalMl,
        consumed: FieldValue.increment(amountMl),
      );
    }
    return updated;
  }

  @override
  Future<WaterIntakeModel> setGoal(int goalMl, {String? scope}) async {
    final uid = scope ?? currentScope();
    final date = _today();
    final current = await _read(uid, date);
    if (goalMl <= 0) return current;
    final goal = WaterDayDocument.goalWithinRules(goalMl);
    final updated = current.copyWith(goalMl: goal);
    if (uid == _guestScope) {
      _guestDays[date] = updated;
    } else {
      // An increment of 0 creates the day at 0 and keeps an existing total.
      _write(uid, date, goalMl: goal, consumed: FieldValue.increment(0));
    }
    return updated;
  }

  @override
  Future<WaterIntakeModel> resetTodayWater({String? scope}) async {
    final uid = scope ?? currentScope();
    final date = _today();
    final current = await _read(uid, date);
    final updated = current.copyWith(consumedMl: 0);
    if (uid == _guestScope) {
      _guestDays[date] = updated;
    } else {
      _write(uid, date, goalMl: current.goalMl, consumed: 0);
    }
    return updated;
  }
}
