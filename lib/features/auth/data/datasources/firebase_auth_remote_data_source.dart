import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../domain/entities/auth_exception.dart';
import '../mappers/firebase_auth_error_mapper.dart';
import '../models/auth_account_model.dart';

/// Result of a Google sign-in at the data-source level.
class GoogleSignInOutcome {
  const GoogleSignInOutcome({required this.account, required this.isNewUser});

  final AuthAccountModel account;
  final bool isNewUser;
}

/// Firebase Authentication operations used by the auth repository.
///
/// Implementations throw [AuthException] with a user-safe message.
abstract class FirebaseAuthRemoteDataSource {
  AuthAccountModel? get currentAccount;

  /// Emits on sign-in, sign-out, and session restore (null when signed out).
  Stream<AuthAccountModel?> accountChanges();

  Future<AuthAccountModel> signInWithEmail({
    required String email,
    required String password,
  });

  /// Creates the account and stores [name] as its display name.
  Future<AuthAccountModel> signUpWithEmail({
    required String name,
    required String email,
    required String password,
  });

  Future<GoogleSignInOutcome> signInWithGoogle();

  Future<void> sendPasswordResetEmail({required String email});

  /// Deletes the signed-in account (a registration the user cancelled right
  /// after creating it, or the user deleting their account).
  Future<void> deleteCurrentAccount();

  /// Firebase provider ids of the signed-in account, for example
  /// `password` or `google.com`; empty when signed out.
  List<String> get currentProviderIds;

  /// Confirms the signed-in email account with its [password].
  Future<void> reauthenticateWithPassword(String password);

  /// Confirms the signed-in Google account by choosing it again.
  Future<void> reauthenticateWithGoogle();

  /// Checks the signed-in account with the server. Throws [AuthException]
  /// when it was disabled or deleted, or its session was revoked.
  Future<void> reloadCurrentAccount();

  /// Signs out of Firebase and clears the cached Google account.
  Future<void> signOut();

  /// Whether the signed-in account's email is verified, as last loaded;
  /// false when signed out.
  bool get isCurrentEmailVerified;

  /// Sends a verification link to the signed-in account's email.
  Future<void> sendEmailVerification();

  /// Loads the signed-in account from the server again and returns whether
  /// its email is verified now.
  Future<bool> reloadEmailVerified();

  /// A current Firebase ID token for the signed-in account (refreshed when
  /// it is about to expire); null when signed out or when it cannot be
  /// obtained.
  Future<String?> getIdToken();
}

/// [FirebaseAuthRemoteDataSource] backed by `firebase_auth`, with Google
/// Sign-In through `google_sign_in` on Android/iOS and a Firebase popup on
/// the web.
class FirebaseAuthRemoteDataSourceImpl implements FirebaseAuthRemoteDataSource {
  FirebaseAuthRemoteDataSourceImpl(
    this._auth, {
    GoogleSignIn? googleSignIn,
    this.iosClientId,
  }) : _googleSignIn = googleSignIn;

  final FirebaseAuth _auth;
  final GoogleSignIn? _googleSignIn;

  /// OAuth client id for iOS (from `firebase_options.dart`). Android reads
  /// its client id from `google-services.json`.
  final String? iosClientId;

  Future<void>? _googleReady;

  GoogleSignIn get _google => _googleSignIn ?? GoogleSignIn.instance;

  static AuthAccountModel _toModel(User user) => AuthAccountModel(
    uid: user.uid,
    displayName: user.displayName,
    email: user.email,
    photoUrl: user.photoURL,
  );

  @override
  AuthAccountModel? get currentAccount {
    final user = _auth.currentUser;
    return user == null ? null : _toModel(user);
  }

  @override
  Stream<AuthAccountModel?> accountChanges() => _auth.authStateChanges().map(
    (user) => user == null ? null : _toModel(user),
  );

  @override
  Future<AuthAccountModel> signInWithEmail({
    required String email,
    required String password,
  }) => _guard(() async {
    final result = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    return _toModel(result.user!);
  });

  @override
  Future<AuthAccountModel> signUpWithEmail({
    required String name,
    required String email,
    required String password,
  }) => _guard(() async {
    final result = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = result.user!;
    final trimmedName = name.trim();
    if (trimmedName.isNotEmpty) {
      try {
        await user.updateDisplayName(trimmedName);
      } on FirebaseAuthException {
        // The account exists; the name is also kept in Firestore.
      }
    }
    return _toModel(user).copyWith(displayName: trimmedName);
  });

  @override
  Future<GoogleSignInOutcome> signInWithGoogle() => _guard(() async {
    final UserCredential result;
    if (kIsWeb) {
      result = await _auth.signInWithPopup(GoogleAuthProvider());
    } else {
      final platform = defaultTargetPlatform;
      if (platform != TargetPlatform.android &&
          platform != TargetPlatform.iOS) {
        throw const AuthException(
          'Google sign-in is not available on this device.',
          code: AuthErrorCode.unavailable,
        );
      }
      await _ensureGoogleReady();
      final account = await _google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const AuthException(
          'Google sign-in failed. Please try again.',
          code: AuthErrorCode.unknown,
        );
      }
      result = await _auth.signInWithCredential(
        GoogleAuthProvider.credential(idToken: idToken),
      );
    }
    return GoogleSignInOutcome(
      account: _toModel(result.user!),
      isNewUser: result.additionalUserInfo?.isNewUser ?? false,
    );
  });

  @override
  Future<void> sendPasswordResetEmail({required String email}) =>
      _guard(() => _auth.sendPasswordResetEmail(email: email.trim()));

  @override
  Future<void> deleteCurrentAccount() => _guard(() async {
    await _auth.currentUser?.delete();
  });

  @override
  List<String> get currentProviderIds => [
    for (final info in _auth.currentUser?.providerData ?? const <UserInfo>[])
      info.providerId,
  ];

  User _signedInUser() {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AuthException(
        'Your session has expired. Please sign in again.',
        code: AuthErrorCode.sessionExpired,
      );
    }
    return user;
  }

  @override
  Future<void> reauthenticateWithPassword(String password) => _guard(() async {
    final user = _signedInUser();
    final email = user.email;
    if (email == null) {
      throw const AuthException(
        'This account does not use a password.',
        code: AuthErrorCode.unavailable,
      );
    }
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: email, password: password),
    );
  });

  @override
  Future<void> reauthenticateWithGoogle() => _guard(() async {
    final user = _signedInUser();
    if (kIsWeb) {
      await user.reauthenticateWithPopup(GoogleAuthProvider());
      return;
    }
    if (!_supportsNativeGoogle) {
      throw const AuthException(
        'Google sign-in is not available on this device.',
        code: AuthErrorCode.unavailable,
      );
    }
    await _ensureGoogleReady();
    final account = await _google.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw const AuthException(
        'Google sign-in failed. Please try again.',
        code: AuthErrorCode.unknown,
      );
    }
    await user.reauthenticateWithCredential(
      GoogleAuthProvider.credential(idToken: idToken),
    );
  });

  @override
  Future<void> reloadCurrentAccount() => _guard(() async {
    await _auth.currentUser?.reload();
  });

  @override
  Future<void> signOut() => _guard(() async {
    // google_sign_in 7 requires initialize() once per app run before any
    // call, including after a restart where the user never opened the
    // picker; otherwise the cached Google account would survive sign-out.
    if (_supportsNativeGoogle) {
      try {
        await _ensureGoogleReady();
        await _google.signOut();
      } on Object {
        // The Firebase session below is what matters.
      }
    }
    await _auth.signOut();
  });

  @override
  bool get isCurrentEmailVerified => _auth.currentUser?.emailVerified ?? false;

  @override
  Future<void> sendEmailVerification() => _guard(() async {
    await _auth.currentUser?.sendEmailVerification();
  });

  @override
  Future<bool> reloadEmailVerified() => _guard(() async {
    await _auth.currentUser?.reload();
    // reload() replaces the user object; read the fresh one.
    return _auth.currentUser?.emailVerified ?? false;
  });

  @override
  Future<String?> getIdToken() async {
    try {
      return await _auth.currentUser?.getIdToken();
    } on Object {
      return null;
    }
  }

  static bool get _supportsNativeGoogle =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> _ensureGoogleReady() => _googleReady ??= _google.initialize(
    clientId: defaultTargetPlatform == TargetPlatform.iOS ? iosClientId : null,
  );

  /// Runs [action], translating provider errors into [AuthException].
  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AuthException {
      rethrow;
    } on FirebaseAuthException catch (error) {
      throw FirebaseAuthErrorMapper.fromFirebaseCode(error.code);
    } on GoogleSignInException catch (error) {
      throw FirebaseAuthErrorMapper.fromGoogleCode(error.code.name);
    } catch (_) {
      throw const AuthException(
        'Something went wrong. Please try again.',
        code: AuthErrorCode.unknown,
      );
    }
  }
}
