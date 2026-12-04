import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../../../../core/storage/local_key_value_store.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../domain/repositories/profile_photo_repository.dart';

/// Keeps the profile photo on this device, per account (owner decision,
/// 2026-12-04: no file storage backend is approved). The key starts with
/// `u:<uid>:`, so deleting the account removes it with the other local data.
class LocalProfilePhotoRepository implements ProfilePhotoRepository {
  LocalProfilePhotoRepository({
    required LocalKeyValueStore store,
    AuthRepository? authRepository,
    ProfilePhotoPicker? picker,
  }) : _store = store,
       _auth = authRepository,
       _picker = picker {
    _authSub = _auth?.userChanges.listen((_) => _notify());
  }

  /// Larger photos are refused rather than filling the device storage.
  static const maxBytes = 600 * 1024;

  final LocalKeyValueStore _store;
  final AuthRepository? _auth;
  final ProfilePhotoPicker? _picker;
  final _changes = StreamController<void>.broadcast();
  StreamSubscription<dynamic>? _authSub;

  String get _key => 'u:${_auth?.currentScopeId ?? 'guest'}:profile_photo_v1';

  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<Uint8List?> getPhoto() async {
    try {
      final stored = await _store.getString(_key);
      if (stored == null || stored.isEmpty) return null;
      return base64Decode(stored);
    } on Object {
      return null;
    }
  }

  @override
  Future<Uint8List?> choosePhoto(ProfilePhotoSource source) async {
    final picker = _picker;
    if (picker == null) {
      throw const ProfilePhotoException(ProfilePhotoFailure.unavailable);
    }
    final bytes = await picker.pick(source);
    if (bytes == null) return null;
    if (bytes.length > maxBytes) {
      throw const ProfilePhotoException(ProfilePhotoFailure.unreadable);
    }
    try {
      await _store.setString(_key, base64Encode(bytes));
    } on Object {
      throw const ProfilePhotoException(ProfilePhotoFailure.storage);
    }
    _notify();
    return bytes;
  }

  @override
  Future<void> removePhoto() async {
    try {
      await _store.remove(_key);
    } on Object {
      throw const ProfilePhotoException(ProfilePhotoFailure.storage);
    }
    _notify();
  }

  void dispose() {
    _authSub?.cancel();
    _changes.close();
  }
}
