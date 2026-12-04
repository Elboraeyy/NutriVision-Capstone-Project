import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../auth/domain/entities/auth_exception.dart';
import '../../../auth/domain/entities/reauth_method.dart';
import '../../domain/entities/profile_settings.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../domain/usecases/clear_user_data.dart';
import '../../domain/usecases/delete_account.dart';
import '../../domain/usecases/export_user_data.dart';
import '../../domain/usecases/get_profile_settings.dart';
import '../../domain/usecases/save_profile_settings.dart';

enum ProfileStatus { initial, loading, loaded, failure }

sealed class ProfileEvent {
  const ProfileEvent();
}

final class ProfileStarted extends ProfileEvent {
  const ProfileStarted();
}

final class ProfileSettingsUpdated extends ProfileEvent {
  const ProfileSettingsUpdated(this.settings);
  final ProfileSettings settings;
}

final class ProfileExportRequested extends ProfileEvent {
  const ProfileExportRequested();
}

final class ProfileClearDataRequested extends ProfileEvent {
  const ProfileClearDataRequested();
}

/// Deletes the account and all its data. [password] is needed when the
/// account signs in with a password (see `ProfileBloc.reauthMethod`); a
/// Google account confirms by choosing the account again.
final class ProfileAccountDeletionRequested extends ProfileEvent {
  const ProfileAccountDeletionRequested({this.password});
  final String? password;
}

final class _ProfileSettingsSynced extends ProfileEvent {
  const _ProfileSettingsSynced(this.settings);
  final ProfileSettings settings;
}

class ProfileState {
  const ProfileState({
    this.status = ProfileStatus.initial,
    this.settings = const ProfileSettings(),
    this.exportedSnapshot,
    this.feedbackMessage,
    this.errorMessage,
    this.isDeletingAccount = false,
  });

  final ProfileStatus status;
  final ProfileSettings settings;
  final Map<String, dynamic>? exportedSnapshot;
  final String? feedbackMessage;
  final String? errorMessage;

  /// True while the account and its data are being deleted.
  final bool isDeletingAccount;

  ProfileState copyWith({
    ProfileStatus? status,
    ProfileSettings? settings,
    Map<String, dynamic>? exportedSnapshot,
    String? feedbackMessage,
    String? errorMessage,
    bool? isDeletingAccount,
  }) {
    return ProfileState(
      status: status ?? this.status,
      settings: settings ?? this.settings,
      exportedSnapshot: exportedSnapshot ?? this.exportedSnapshot,
      feedbackMessage: feedbackMessage,
      errorMessage: errorMessage,
      isDeletingAccount: isDeletingAccount ?? this.isDeletingAccount,
    );
  }
}

class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  ProfileBloc({
    required this.getSettings,
    required this.saveSettings,
    required this.exportUserData,
    required this.clearUserData,
    this.deleteAccount,
    ProfileRepository? repository,
  }) : _repository = repository,
       super(const ProfileState()) {
    on<ProfileStarted>(_onStarted);
    on<ProfileSettingsUpdated>(_onUpdated);
    on<ProfileExportRequested>(_onExported);
    on<ProfileClearDataRequested>(_onCleared);
    on<ProfileAccountDeletionRequested>(_onAccountDeletionRequested);
    on<_ProfileSettingsSynced>(_onExternalSynced);

    _sub = _repository?.changes.listen((settings) {
      if (!isClosed) {
        add(_ProfileSettingsSynced(settings));
      }
    });
  }

  final GetProfileSettings getSettings;
  final SaveProfileSettings saveSettings;
  final ExportUserData exportUserData;
  final ClearUserData clearUserData;

  /// Account deletion; null where it is not offered (isolated tests).
  final DeleteAccount? deleteAccount;

  final ProfileRepository? _repository;

  /// How the user confirms their identity before deleting the account; null
  /// when it cannot be confirmed (signed out, or deletion not offered).
  ReauthMethod? get reauthMethod => deleteAccount?.reauthMethod;

  /// Shown when deleting the account fails for another reason.
  static const accountDeletionFailedMessage =
      'Couldn’t delete your account. Check your connection and try again.';
  StreamSubscription<ProfileSettings>? _sub;

  Future<void> _onStarted(
    ProfileStarted event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(status: ProfileStatus.loading));
    try {
      await _repository?.initialize();
      final settings = await getSettings();
      emit(state.copyWith(status: ProfileStatus.loaded, settings: settings));
    } catch (_) {
      emit(
        state.copyWith(
          status: ProfileStatus.failure,
          errorMessage: 'Couldn’t load your settings. Try again.',
        ),
      );
    }
  }

  void _onExternalSynced(
    _ProfileSettingsSynced event,
    Emitter<ProfileState> emit,
  ) {
    emit(
      state.copyWith(status: ProfileStatus.loaded, settings: event.settings),
    );
  }

  Future<void> _onUpdated(
    ProfileSettingsUpdated event,
    Emitter<ProfileState> emit,
  ) async {
    try {
      await saveSettings(event.settings);
      emit(
        state.copyWith(
          status: ProfileStatus.loaded,
          settings: event.settings,
          feedbackMessage: 'Preferences saved.',
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: ProfileStatus.failure,
          errorMessage: 'Couldn’t save your preferences. Try again.',
        ),
      );
    }
  }

  Future<void> _onExported(
    ProfileExportRequested event,
    Emitter<ProfileState> emit,
  ) async {
    try {
      final data = await exportUserData();
      emit(
        state.copyWith(
          status: ProfileStatus.loaded,
          exportedSnapshot: data,
          feedbackMessage: 'Prepared your personal nutrition summary export.',
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: ProfileStatus.failure,
          errorMessage: 'Couldn’t prepare your export. Try again.',
        ),
      );
    }
  }

  Future<void> _onCleared(
    ProfileClearDataRequested event,
    Emitter<ProfileState> emit,
  ) async {
    try {
      await clearUserData();
      emit(
        state.copyWith(
          status: ProfileStatus.loaded,
          feedbackMessage: 'Cleared your logged meals and water history.',
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: ProfileStatus.failure,
          errorMessage: 'Couldn’t clear your logs. Try again.',
        ),
      );
    }
  }

  /// Deletes the account. On success the session ends and the app-wide
  /// session guard shows the confirmation; failures keep the account and
  /// report a message the user can act on.
  Future<void> _onAccountDeletionRequested(
    ProfileAccountDeletionRequested event,
    Emitter<ProfileState> emit,
  ) async {
    final delete = deleteAccount;
    if (delete == null || state.isDeletingAccount) return;
    emit(state.copyWith(isDeletingAccount: true));
    try {
      await delete(password: event.password);
      emit(state.copyWith(isDeletingAccount: false));
    } on AuthException catch (error) {
      emit(
        state.copyWith(
          isDeletingAccount: false,
          errorMessage: switch (error.code) {
            // The Google picker was closed: nothing to report.
            AuthErrorCode.cancelled => null,
            AuthErrorCode.invalidCredentials =>
              'Incorrect password. Your account was not deleted.',
            AuthErrorCode.requiresRecentLogin =>
              'Please confirm it’s you again to finish deleting your account.',
            _ => error.message,
          },
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          isDeletingAccount: false,
          errorMessage: accountDeletionFailedMessage,
        ),
      );
    }
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
