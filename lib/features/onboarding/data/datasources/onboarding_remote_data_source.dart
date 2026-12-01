import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/onboarding_profile.dart';
import '../models/onboarding_preferences_section.dart';

/// One read of the onboarding section.
///
/// [section] is the stored map, or null when there is none. [isConfirmed]
/// tells whether that answer can be trusted: a stored section always can;
/// "no section" can only when it came from the server, because an empty
/// cache (a new device that is offline) does not mean the account has no
/// profile.
typedef OnboardingSnapshot = ({Object? section, bool isConfirmed});

/// The signed-in account's onboarding profile in Firestore
/// (`users/{uid}/preferences/current`, section `onboarding`).
abstract interface class OnboardingRemoteDataSource {
  /// Emits the cached section first (also offline), then again on every
  /// change and when the server confirms it.
  Stream<OnboardingSnapshot> watchOnboarding(String uid);

  /// Replaces the onboarding section only. The cache updates at once; the
  /// returned future completes when the server confirms, so callers must not
  /// wait for it (it never completes while offline).
  Future<void> saveOnboarding(String uid, OnboardingProfile profile);
}

/// [OnboardingRemoteDataSource] backed by Cloud Firestore.
class FirestoreOnboardingRemoteDataSource
    implements OnboardingRemoteDataSource {
  FirestoreOnboardingRemoteDataSource(this._firestore);

  final FirebaseFirestore _firestore;

  // `users` is the profile collection owned by the auth feature.
  DocumentReference<Map<String, dynamic>> _doc(String uid) => _firestore
      .collection('users')
      .doc(uid)
      .collection(OnboardingPreferencesSection.collection)
      .doc(OnboardingPreferencesSection.documentId);

  @override
  Stream<OnboardingSnapshot> watchOnboarding(String uid) => _doc(uid)
      // Metadata changes report the moment the server confirms the cache.
      .snapshots(includeMetadataChanges: true)
      .map((snapshot) {
        final section = snapshot.data()?[OnboardingPreferencesSection.field];
        return (
          section: section,
          isConfirmed: section != null || !snapshot.metadata.isFromCache,
        );
      });

  @override
  Future<void> saveOnboarding(String uid, OnboardingProfile profile) {
    return _doc(uid).set(
      {
        OnboardingPreferencesSection.schemaVersionField:
            OnboardingPreferencesSection.schemaVersion,
        OnboardingPreferencesSection.field:
            OnboardingPreferencesSection.toFirestore(profile),
        OnboardingPreferencesSection.updatedAtField:
            FieldValue.serverTimestamp(),
      },
      SetOptions(
        mergeFields: [
          OnboardingPreferencesSection.schemaVersionField,
          OnboardingPreferencesSection.field,
          OnboardingPreferencesSection.updatedAtField,
        ],
      ),
    );
  }
}
