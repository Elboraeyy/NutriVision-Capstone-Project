import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/profile_settings.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../domain/usecases/clear_user_data.dart';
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
  });

  final ProfileStatus status;
  final ProfileSettings settings;
  final Map<String, dynamic>? exportedSnapshot;
  final String? feedbackMessage;
  final String? errorMessage;

  ProfileState copyWith({
    ProfileStatus? status,
    ProfileSettings? settings,
    Map<String, dynamic>? exportedSnapshot,
    String? feedbackMessage,
    String? errorMessage,
  }) {
    return ProfileState(
      status: status ?? this.status,
      settings: settings ?? this.settings,
      exportedSnapshot: exportedSnapshot ?? this.exportedSnapshot,
      feedbackMessage: feedbackMessage,
      errorMessage: errorMessage,
    );
  }
}

class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  ProfileBloc({
    required this.getSettings,
    required this.saveSettings,
    required this.exportUserData,
    required this.clearUserData,
    ProfileRepository? repository,
  }) : _repository = repository,
       super(const ProfileState()) {
    on<ProfileStarted>(_onStarted);
    on<ProfileSettingsUpdated>(_onUpdated);
    on<ProfileExportRequested>(_onExported);
    on<ProfileClearDataRequested>(_onCleared);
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
  final ProfileRepository? _repository;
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
          feedbackMessage: 'Cleared logged meals and today’s hydration.',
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

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
