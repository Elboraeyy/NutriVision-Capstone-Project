import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../../core/storage/local_key_value_store.dart';
import '../datasources/user_profile_remote_data_source.dart';
import '../models/user_profile_document.dart';

/// Background, retrying writer for `users/{uid}` profile documents.
///
/// Sign-in never waits for Firestore:
/// - Changes are queued per UID and saved on the device, so nothing is lost
///   if the app closes or the device is offline.
/// - Only the signed-in account's queue is written (the security rules allow
///   nothing else).
/// - Temporary failures (offline, timeouts, `unavailable`, ...) are retried
///   with [retryDelays]; anything still queued is written on the next
///   sign-in or app start.
/// - Permanent failures ([ProfileWriteException.isPermanent], such as
///   `permission-denied`) stop at once without retrying. The change stays
///   queued and saved, and is tried once more on the next sign-in or app
///   start, so it goes through after the cause (for example undeployed
///   rules) is fixed.
/// - One writer runs at a time and the document id is the UID, so the
///   profile is never created twice.
class UserProfileSync {
  UserProfileSync({
    required UserProfileRemoteDataSource remote,
    required LocalKeyValueStore store,
    this.writeTimeout = const Duration(seconds: 15),
    this.retryDelays = defaultRetryDelays,
  }) : _remote = remote,
       _store = store;

  static const pendingKey = 'auth.pending_profile_sync_v1';

  static const defaultRetryDelays = [
    Duration(seconds: 2),
    Duration(seconds: 10),
    Duration(seconds: 30),
  ];

  final UserProfileRemoteDataSource _remote;
  final LocalKeyValueStore _store;
  final Duration writeTimeout;

  /// Waits between failed attempts; when exhausted, the change stays queued.
  final List<Duration> retryDelays;

  final Map<String, UserProfileDocument> _pending = {};

  /// Accounts whose last attempt failed permanently in this app run; they
  /// are not written again until new data is queued or the app restarts.
  final Set<String> _stopped = {};
  String? _activeUid;
  Future<void>? _running;

  bool hasPending(String uid) => _pending.containsKey(uid);

  /// True when a queued, not yet written change for [uid] records that the
  /// terms were accepted on this device.
  bool hasPendingTermsAcceptance(String uid) =>
      _pending[uid]?.termsAccepted ?? false;

  /// True when [uid]'s queued change failed permanently in this app run.
  bool isStopped(String uid) => _stopped.contains(uid);

  /// Completes when the current background write (if any) finishes.
  Future<void> get idle => _running ?? Future<void>.value();

  /// Loads changes saved before the app last closed.
  Future<void> restore() async {
    final raw = await _store.getString(pendingKey);
    final decoded = SharedPreferencesKeyValueStore.tryDecodeMap(raw);
    if (decoded == null) return;
    for (final entry in decoded.entries) {
      final value = entry.value;
      if (value is! Map) continue;
      try {
        final saved = UserProfileDocument.fromJson(
          Map<String, dynamic>.from(value),
        );
        final current = _pending[entry.key];
        _pending[entry.key] = current == null
            ? saved
            : saved.mergedWith(current);
      } on Object {
        // Skip an unreadable entry instead of failing the restore.
      }
    }
  }

  /// Queues [profile] and starts writing it for the signed-in account.
  void enqueue(UserProfileDocument profile) {
    // New data (a new sign-in) gets one fresh attempt even after a
    // permanent failure, in case the cause has been fixed.
    _stopped.remove(profile.uid);
    final current = _pending[profile.uid];
    _pending[profile.uid] = current == null
        ? profile
        : current.mergedWith(profile);
    unawaited(_save());
    flush(profile.uid);
  }

  /// Writes queued changes for [uid] (the signed-in account) in the
  /// background.
  ///
  /// Also restarts a change whose temporary-failure retries ran out (for
  /// example when the app returns to the foreground after being offline).
  /// A change stopped by a permanent failure waits for new data or the next
  /// app start.
  void flush(String uid) {
    _activeUid = uid;
    if (!_pending.containsKey(uid) || _stopped.contains(uid)) return;
    _running ??= _drain().whenComplete(() {
      _running = null;
    });
  }

  /// Stops writing (sign-out); queued changes stay saved for next time.
  void pause() => _activeUid = null;

  /// Drops queued changes for [uid] (a registration that was cancelled).
  Future<void> discard(String uid) async {
    _pending.remove(uid);
    if (_activeUid == uid) _activeUid = null;
    await _save();
  }

  Future<void> _drain() async {
    var failures = 0;
    while (true) {
      final uid = _activeUid;
      final profile = uid == null ? null : _pending[uid];
      if (uid == null || profile == null) return;
      try {
        await _remote.upsertProfile(profile).timeout(writeTimeout);
        if (identical(_pending[uid], profile)) {
          _pending.remove(uid);
          await _save();
        }
        failures = 0;
      } on ProfileWriteException catch (error) {
        if (error.isPermanent) {
          // Retrying cannot fix this; keep the change for a later run.
          debugPrint('User profile sync stopped (${error.code}).');
          _stopped.add(uid);
          return;
        }
        debugPrint('User profile sync failed (${error.code}); will retry.');
        if (failures >= retryDelays.length) return;
        await Future<void>.delayed(retryDelays[failures++]);
      } catch (error) {
        // Timeouts and transport errors are temporary. No personal data in
        // logs: only the error type.
        debugPrint('User profile sync failed (${error.runtimeType}).');
        if (failures >= retryDelays.length) return;
        await Future<void>.delayed(retryDelays[failures++]);
      }
    }
  }

  Future<void> _save() async {
    if (_pending.isEmpty) {
      await _store.remove(pendingKey);
      return;
    }
    await _store.setString(
      pendingKey,
      jsonEncode({
        for (final entry in _pending.entries) entry.key: entry.value.toJson(),
      }),
    );
  }
}
