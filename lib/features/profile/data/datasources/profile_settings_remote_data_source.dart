import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/profile_settings.dart';
import '../models/settings_preferences_section.dart';

/// The signed-in account's synced settings in Firestore
/// (`users/{uid}/preferences/current`, section `settings`).
abstract interface class ProfileSettingsRemoteDataSource {
  /// The stored settings section, or null when there is none. Emits the
  /// cached value first (also offline), then again on every change.
  Stream<Object?> watchSettings(String uid);

  /// Replaces the settings section only (without the device-only
  /// `pushPermissionStatus`). The cache updates at once; the returned future
  /// completes when the server confirms, so callers must not wait for it.
  Future<void> saveSettings(String uid, ProfileSettings settings);
}

/// [ProfileSettingsRemoteDataSource] backed by Cloud Firestore.
class FirestoreProfileSettingsRemoteDataSource
    implements ProfileSettingsRemoteDataSource {
  FirestoreProfileSettingsRemoteDataSource(this._firestore);

  final FirebaseFirestore _firestore;

  // `users` is the profile collection owned by the auth feature.
  DocumentReference<Map<String, dynamic>> _doc(String uid) => _firestore
      .collection('users')
      .doc(uid)
      .collection(SettingsPreferencesSection.collection)
      .doc(SettingsPreferencesSection.documentId);

  @override
  Stream<Object?> watchSettings(String uid) => _doc(
    uid,
  ).snapshots().map((s) => s.data()?[SettingsPreferencesSection.field]);

  @override
  Future<void> saveSettings(String uid, ProfileSettings settings) {
    return _doc(uid).set(
      {
        SettingsPreferencesSection.schemaVersionField:
            SettingsPreferencesSection.schemaVersion,
        SettingsPreferencesSection.field:
            SettingsPreferencesSection.toFirestore(settings),
        SettingsPreferencesSection.updatedAtField: FieldValue.serverTimestamp(),
      },
      SetOptions(
        mergeFields: [
          SettingsPreferencesSection.schemaVersionField,
          SettingsPreferencesSection.field,
          SettingsPreferencesSection.updatedAtField,
        ],
      ),
    );
  }
}
