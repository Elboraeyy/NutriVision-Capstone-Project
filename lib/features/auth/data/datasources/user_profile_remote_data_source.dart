import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_profile_document.dart';

/// A profile read or write that Firestore rejected.
///
/// [isPermanent] errors (for example `permission-denied`) fail the same way
/// until something outside the app changes (rules, data, project setup), so
/// retrying them right away cannot help. The others are temporary.
class ProfileWriteException implements Exception {
  const ProfileWriteException(this.code) : isPermanent = false;

  ProfileWriteException.fromCode(this.code)
    : isPermanent = permanentCodes.contains(code);

  /// Firestore status codes that retrying will not fix.
  static const permanentCodes = {
    'permission-denied',
    'invalid-argument',
    'failed-precondition',
    'out-of-range',
    'unimplemented',
    'not-found',
    'already-exists',
    'data-loss',
  };

  /// The Firestore status code, e.g. `permission-denied` or `unavailable`.
  final String code;
  final bool isPermanent;

  @override
  String toString() =>
      'ProfileWriteException($code, ${isPermanent ? 'permanent' : 'temporary'})';
}

/// Stores the signed-in user's profile document (`users/{uid}`).
abstract class UserProfileRemoteDataSource {
  /// Creates the document on first sign-in and refreshes it afterwards
  /// without overwriting `createdAt` or saved preferences.
  ///
  /// Throws [ProfileWriteException] when Firestore rejects the request.
  Future<void> upsertProfile(UserProfileDocument profile);

  /// Whether `users/{uid}` records that the terms were accepted
  /// (`termsAcceptedAt` is set). False when the document does not exist.
  ///
  /// Throws [ProfileWriteException] when Firestore rejects the read.
  Future<bool> hasAcceptedTerms(String uid);

  /// Replaces `fullName` in `users/{uid}` with a name the user chose.
  ///
  /// Throws [ProfileWriteException] when Firestore rejects the request.
  Future<void> updateFullName(String uid, String name);
}

/// [UserProfileRemoteDataSource] backed by Cloud Firestore.
class FirestoreUserProfileRemoteDataSource
    implements UserProfileRemoteDataSource {
  FirestoreUserProfileRemoteDataSource(this._firestore);

  final FirebaseFirestore _firestore;

  /// Server timestamps still waiting to be written (an offline write) read
  /// as an estimate instead of null, so a queued `createdAt` or
  /// `termsAcceptedAt` is never sent again. The rules reject a second value
  /// for those write-once fields.
  static const _readOptions = GetOptions(
    serverTimestampBehavior: ServerTimestampBehavior.estimate,
  );

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _firestore.collection(UserProfileDocument.collection).doc(uid);

  @override
  Future<bool> hasAcceptedTerms(String uid) async {
    try {
      final snapshot = await _doc(uid).get(_readOptions);
      return snapshot.data()?['termsAcceptedAt'] != null;
    } on FirebaseException catch (error) {
      throw ProfileWriteException.fromCode(error.code);
    }
  }

  @override
  Future<void> updateFullName(String uid, String name) async {
    try {
      await _doc(uid).update({
        'fullName': UserProfileDocument.fitFullName(name),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (error) {
      throw ProfileWriteException.fromCode(error.code);
    }
  }

  @override
  Future<void> upsertProfile(UserProfileDocument profile) async {
    final ref = _doc(profile.uid);
    try {
      final snapshot = await ref.get(_readOptions);
      await ref.set(
        profile.toWritePayload(
          existing: snapshot.data(),
          timestamp: FieldValue.serverTimestamp(),
        ),
        SetOptions(merge: true),
      );
    } on FirebaseException catch (error) {
      throw ProfileWriteException.fromCode(error.code);
    }
  }
}
