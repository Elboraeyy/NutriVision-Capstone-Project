import 'package:cloud_firestore/cloud_firestore.dart';

/// All of an account's data in Firestore (`users/{uid}` and its
/// subcollections), for deleting the account and exporting its data.
abstract interface class AccountDataRemoteDataSource {
  /// Deletes every subcollection document, then `users/{uid}` last.
  ///
  /// Needs the server: throws when it cannot be reached or a delete is
  /// rejected. Safe to call again after a failure (deleting what is already
  /// gone succeeds).
  Future<void> deleteAll(String uid);

  /// Deletes every logged meal and every water day of the account (all
  /// dates, not only the recent ones shown in the app). Needs the server,
  /// like [deleteAll]; safe to call again.
  Future<void> deleteLogs(String uid);

  /// Every stored document of the account as plain JSON values (timestamps
  /// as ISO strings): `profile` (`users/{uid}`) and one list per
  /// subcollection. Throws when neither the server nor the cache can answer.
  Future<Map<String, Object?>> exportAll(String uid);
}

/// [AccountDataRemoteDataSource] backed by Cloud Firestore.
class FirestoreAccountDataRemoteDataSource
    implements AccountDataRemoteDataSource {
  FirestoreAccountDataRemoteDataSource(
    this._firestore, {
    this.timeout = const Duration(seconds: 20),
  });

  final FirebaseFirestore _firestore;

  /// Longest wait for each server step; offline writes never complete, so
  /// deletion fails instead of waiting forever.
  final Duration timeout;

  /// Every per-user subcollection under `users/{uid}`. Clients cannot list
  /// subcollections, so this fixed list must match `firestore.rules` (a test
  /// checks it).
  static const subcollections = [
    'preferences',
    'savedRecipes',
    'favoriteFoods',
    'mealLogs',
    'mealPlans',
    'waterDays',
  ];

  /// Documents deleted per batch (Firestore allows up to 500 writes).
  static const _pageSize = 400;

  // `users` is the profile collection owned by the auth feature.
  DocumentReference<Map<String, dynamic>> _user(String uid) =>
      _firestore.collection('users').doc(uid);

  /// The subcollections holding logs (see [deleteLogs]).
  static const logSubcollections = ['mealLogs', 'waterDays'];

  @override
  Future<void> deleteAll(String uid) async {
    for (final name in subcollections) {
      await _deleteCollection(uid, name);
    }
    // Last, so a failure above leaves the profile to retry from.
    await _user(uid).delete().timeout(timeout);
  }

  @override
  Future<void> deleteLogs(String uid) async {
    for (final name in logSubcollections) {
      await _deleteCollection(uid, name);
    }
  }

  /// Deletes every document of one subcollection in batches, reading from
  /// the server so documents not in this device's cache are included.
  Future<void> _deleteCollection(String uid, String name) async {
    final collection = _user(uid).collection(name);
    while (true) {
      final page = await collection
          .limit(_pageSize)
          .get(const GetOptions(source: Source.server))
          .timeout(timeout);
      if (page.docs.isEmpty) return;
      final batch = _firestore.batch();
      for (final doc in page.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit().timeout(timeout);
      if (page.docs.length < _pageSize) return;
    }
  }

  @override
  Future<Map<String, Object?>> exportAll(String uid) async {
    final profile = await _user(uid).get().timeout(timeout);
    final export = <String, Object?>{'profile': _plain(profile.data())};
    for (final name in subcollections) {
      final docs = await _user(uid).collection(name).get().timeout(timeout);
      export[name] = [
        for (final doc in docs.docs) {'id': doc.id, ..._plainMap(doc.data())},
      ];
    }
    return export;
  }

  static Map<String, Object?> _plainMap(Map<String, dynamic> data) => {
    for (final entry in data.entries) entry.key: _plain(entry.value),
  };

  static Object? _plain(Object? value) => switch (value) {
    Timestamp() => value.toDate().toUtc().toIso8601String(),
    Map<String, dynamic>() => _plainMap(value),
    Map() => {
      for (final entry in value.entries)
        entry.key.toString(): _plain(entry.value),
    },
    List() => value.map(_plain).toList(growable: false),
    _ => value,
  };
}
