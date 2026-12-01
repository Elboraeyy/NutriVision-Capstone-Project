import '../../domain/entities/auth_limits.dart';

/// The Firestore `users/{uid}` document for a signed-in account.
///
/// Holds profile fields only; credentials stay in Firebase Authentication.
class UserProfileDocument {
  const UserProfileDocument({
    required this.uid,
    required this.email,
    this.fullName,
    this.photoUrl,
    this.termsAccepted = false,
  });

  factory UserProfileDocument.fromJson(Map<String, dynamic> json) =>
      UserProfileDocument(
        uid: json['uid'] as String,
        email: json['email'] as String? ?? '',
        fullName: json['fullName'] as String?,
        photoUrl: json['photoUrl'] as String?,
        termsAccepted: json['termsAccepted'] as bool? ?? false,
      );

  static const collection = 'users';

  /// Every field the app may write. `firestore.rules` allows exactly these.
  static const allowedFields = {
    'uid',
    'email',
    'fullName',
    'photoUrl',
    'createdAt',
    'updatedAt',
    'preferences',
    'termsAcceptedAt',
  };

  final String uid;
  final String email;

  /// Initial name (sign-up form or Google account).
  final String? fullName;

  /// Initial photo (Google account).
  final String? photoUrl;

  /// True when the user accepted the terms during this registration.
  final bool termsAccepted;

  /// Combines a queued sync with a newer one for the same account, keeping
  /// any value either of them carries.
  UserProfileDocument mergedWith(UserProfileDocument newer) =>
      UserProfileDocument(
        uid: uid,
        email: newer.email.isNotEmpty ? newer.email : email,
        fullName: _filled(newer.fullName) ?? fullName,
        photoUrl: _filled(newer.photoUrl) ?? photoUrl,
        termsAccepted: termsAccepted || newer.termsAccepted,
      );

  Map<String, dynamic> toJson() => {
    'uid': uid,
    'email': email,
    'fullName': fullName,
    'photoUrl': photoUrl,
    'termsAccepted': termsAccepted,
  };

  /// Fields to merge into the stored document.
  ///
  /// - `email` and `updatedAt` are always written (the email comes from
  ///   Firebase Auth, so it always matches the signed-in account).
  /// - `fullName` and `photoUrl` only fill in missing values, so names or
  ///   photos edited later are never replaced by the Google account's.
  ///   `fullName` always fits the rules' length limit ([fitFullName]).
  /// - `createdAt`, `preferences`, and `termsAcceptedAt` are written once.
  ///
  /// [timestamp] is the server timestamp sentinel supplied by the data source.
  Map<String, dynamic> toWritePayload({
    required Map<String, dynamic>? existing,
    required Object timestamp,
  }) {
    final name = fitFullName(fullName);
    final photo = _filled(photoUrl);
    bool missing(String key) {
      final value = existing?[key];
      return value == null || (value is String && value.trim().isEmpty);
    }

    return {
      'uid': uid,
      'email': email,
      if (name != null && missing('fullName')) 'fullName': name,
      if (photo != null && missing('photoUrl')) 'photoUrl': photo,
      if (missing('createdAt')) 'createdAt': timestamp,
      if (existing?['preferences'] == null) 'preferences': <String, dynamic>{},
      if (termsAccepted && missing('termsAcceptedAt'))
        'termsAcceptedAt': timestamp,
      'updatedAt': timestamp,
    };
  }

  /// The `fullName` value stored in Firestore, always within
  /// [AuthLimits.maxNameLength] (the `firestore.rules` limit).
  ///
  /// Names typed by the user never get here too long: Sign Up rejects them
  /// with a message. A name supplied by a sign-in provider (a Google
  /// display name) that is longer is shortened to its first
  /// [AuthLimits.maxNameLength] UTF-16 units, cut between characters (a
  /// surrogate pair such as an emoji is never split) and trimmed.
  static String? fitFullName(String? value) {
    final name = _filled(value);
    if (name == null || name.length <= AuthLimits.maxNameLength) return name;
    final buffer = StringBuffer();
    var units = 0;
    for (final rune in name.runes) {
      final width = rune > 0xFFFF ? 2 : 1;
      if (units + width > AuthLimits.maxNameLength) break;
      buffer.writeCharCode(rune);
      units += width;
    }
    return _filled(buffer.toString());
  }

  static String? _filled(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }
}
