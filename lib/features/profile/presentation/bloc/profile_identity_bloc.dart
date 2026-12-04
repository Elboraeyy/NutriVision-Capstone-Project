import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../auth/domain/entities/auth_exception.dart';
import '../../../auth/domain/usecases/update_display_name.dart';
import '../../domain/repositories/profile_photo_repository.dart';
import '../../domain/usecases/manage_profile_photo.dart';

sealed class ProfileIdentityEvent {
  const ProfileIdentityEvent();
}

/// Loads the photo, and reloads it whenever the account changes.
final class ProfileIdentityStarted extends ProfileIdentityEvent {
  const ProfileIdentityStarted();
}

final class ProfilePhotoChosen extends ProfileIdentityEvent {
  const ProfilePhotoChosen(this.source);
  final ProfilePhotoSource source;
}

final class ProfilePhotoRemoved extends ProfileIdentityEvent {
  const ProfilePhotoRemoved();
}

final class ProfileNameSaved extends ProfileIdentityEvent {
  const ProfileNameSaved(this.name);
  final String name;
}

final class _ProfilePhotoReloaded extends ProfileIdentityEvent {
  const _ProfilePhotoReloaded();
}

/// A short message for the user after a change (shown once, as a toast).
class ProfileIdentityFeedback {
  const ProfileIdentityFeedback(this.message, {this.isError = false});

  final String message;
  final bool isError;
}

class ProfileIdentityState {
  const ProfileIdentityState({
    this.photo,
    this.photoBusy = false,
    this.nameBusy = false,
    this.feedback,
    this.feedbackCounter = 0,
  });

  /// The profile photo kept on this device, or null.
  final Uint8List? photo;
  final bool photoBusy;
  final bool nameBusy;
  final ProfileIdentityFeedback? feedback;

  /// Grows with each new [feedback], so listeners show it once.
  final int feedbackCounter;

  ProfileIdentityState copyWith({
    Uint8List? photo,
    bool clearPhoto = false,
    bool? photoBusy,
    bool? nameBusy,
    ProfileIdentityFeedback? feedback,
  }) {
    return ProfileIdentityState(
      photo: clearPhoto ? null : photo ?? this.photo,
      photoBusy: photoBusy ?? this.photoBusy,
      nameBusy: nameBusy ?? this.nameBusy,
      feedback: feedback ?? this.feedback,
      feedbackCounter: feedback == null ? feedbackCounter : feedbackCounter + 1,
    );
  }
}

/// The user's profile photo and name (owner request, 2026-12-04): shared by
/// Profile, Edit profile, and the avatars on Home and Progress.
class ProfileIdentityBloc
    extends Bloc<ProfileIdentityEvent, ProfileIdentityState> {
  ProfileIdentityBloc({
    required GetProfilePhoto getPhoto,
    required ChooseProfilePhoto choosePhoto,
    required RemoveProfilePhoto removePhoto,
    required UpdateDisplayName updateName,
    Stream<void>? photoChanges,
  }) : _getPhoto = getPhoto,
       _choosePhoto = choosePhoto,
       _removePhoto = removePhoto,
       _updateName = updateName,
       super(const ProfileIdentityState()) {
    on<ProfileIdentityStarted>(_onStarted);
    on<_ProfilePhotoReloaded>(_onReloaded);
    on<ProfilePhotoChosen>(_onChosen);
    on<ProfilePhotoRemoved>(_onRemoved);
    on<ProfileNameSaved>(_onNameSaved);
    _changesSub = photoChanges?.listen((_) {
      if (!isClosed) add(const _ProfilePhotoReloaded());
    });
  }

  final GetProfilePhoto _getPhoto;
  final ChooseProfilePhoto _choosePhoto;
  final RemoveProfilePhoto _removePhoto;
  final UpdateDisplayName _updateName;
  StreamSubscription<void>? _changesSub;

  static const photoSavedMessage = 'Profile photo updated.';
  static const photoRemovedMessage = 'Profile photo removed.';
  static const nameSavedMessage = 'Your name was updated.';
  static const nameFailedMessage = 'Couldn’t save your name. Try again.';

  static String photoFailureMessage(ProfilePhotoFailure failure) =>
      switch (failure) {
        ProfilePhotoFailure.permissionDenied =>
          'Allow access to your camera or photos in Settings to add a photo.',
        ProfilePhotoFailure.unavailable =>
          'Photos can’t be added on this device.',
        ProfilePhotoFailure.unreadable =>
          'That photo couldn’t be used. Try another one.',
        ProfilePhotoFailure.storage => 'Couldn’t save your photo. Try again.',
      };

  Future<void> _onStarted(
    ProfileIdentityStarted event,
    Emitter<ProfileIdentityState> emit,
  ) => _reload(emit);

  Future<void> _onReloaded(
    _ProfilePhotoReloaded event,
    Emitter<ProfileIdentityState> emit,
  ) => _reload(emit);

  Future<void> _reload(Emitter<ProfileIdentityState> emit) async {
    final photo = await _getPhoto();
    emit(state.copyWith(photo: photo, clearPhoto: photo == null));
  }

  Future<void> _onChosen(
    ProfilePhotoChosen event,
    Emitter<ProfileIdentityState> emit,
  ) async {
    if (state.photoBusy) return;
    emit(state.copyWith(photoBusy: true));
    try {
      final photo = await _choosePhoto(event.source);
      if (photo == null) {
        // Cancelled: nothing changed, nothing to say.
        emit(state.copyWith(photoBusy: false));
        return;
      }
      emit(
        state.copyWith(
          photo: photo,
          photoBusy: false,
          feedback: const ProfileIdentityFeedback(photoSavedMessage),
        ),
      );
    } on ProfilePhotoException catch (error) {
      emit(
        state.copyWith(
          photoBusy: false,
          feedback: ProfileIdentityFeedback(
            photoFailureMessage(error.failure),
            isError: true,
          ),
        ),
      );
    }
  }

  Future<void> _onRemoved(
    ProfilePhotoRemoved event,
    Emitter<ProfileIdentityState> emit,
  ) async {
    if (state.photoBusy || state.photo == null) return;
    emit(state.copyWith(photoBusy: true));
    try {
      await _removePhoto();
      emit(
        state.copyWith(
          clearPhoto: true,
          photoBusy: false,
          feedback: const ProfileIdentityFeedback(photoRemovedMessage),
        ),
      );
    } on ProfilePhotoException catch (error) {
      emit(
        state.copyWith(
          photoBusy: false,
          feedback: ProfileIdentityFeedback(
            photoFailureMessage(error.failure),
            isError: true,
          ),
        ),
      );
    }
  }

  Future<void> _onNameSaved(
    ProfileNameSaved event,
    Emitter<ProfileIdentityState> emit,
  ) async {
    if (state.nameBusy) return;
    emit(state.copyWith(nameBusy: true));
    try {
      await _updateName(event.name);
      emit(
        state.copyWith(
          nameBusy: false,
          feedback: const ProfileIdentityFeedback(nameSavedMessage),
        ),
      );
    } on AuthException catch (error) {
      final known =
          error.message == UpdateDisplayName.emptyMessage ||
          error.message == UpdateDisplayName.tooLongMessage;
      emit(
        state.copyWith(
          nameBusy: false,
          feedback: ProfileIdentityFeedback(
            known ? error.message : nameFailedMessage,
            isError: true,
          ),
        ),
      );
    } on Object {
      emit(
        state.copyWith(
          nameBusy: false,
          feedback: const ProfileIdentityFeedback(
            nameFailedMessage,
            isError: true,
          ),
        ),
      );
    }
  }

  @override
  Future<void> close() {
    _changesSub?.cancel();
    return super.close();
  }
}
