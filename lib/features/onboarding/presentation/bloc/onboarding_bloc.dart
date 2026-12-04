import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/nutrition_targets.dart';
import '../../domain/entities/onboarding_profile.dart';
import '../../domain/repositories/onboarding_repository.dart';
import '../../domain/usecases/complete_onboarding.dart';
import '../../domain/usecases/save_onboarding_draft.dart';

enum OnboardingStatus { editing, saving, completed, failure }

class OnboardingState {
  const OnboardingState({
    this.profile = const OnboardingProfile(),
    this.status = OnboardingStatus.editing,
    this.message,
    this.statusChecks = 0,
    this.profileUnavailable = false,
  });

  final OnboardingProfile profile;
  final OnboardingStatus status;
  final String? message;

  /// Increments each time [OnboardingStatusRequested] finishes loading the
  /// signed-in account's profile, so listeners know [profile] is current.
  final int statusChecks;

  /// Set by the last status check when the account's profile could not be
  /// loaded (for example a new device that is offline). [profile] is then
  /// empty and must not be read as "onboarding not done".
  final bool profileUnavailable;

  NutritionTargets get targets => profile.effectiveTargets;

  OnboardingState copyWith({
    OnboardingProfile? profile,
    OnboardingStatus? status,
    String? message,
    int? statusChecks,
    bool? profileUnavailable,
  }) {
    return OnboardingState(
      profile: profile ?? this.profile,
      status: status ?? this.status,
      message: message,
      statusChecks: statusChecks ?? this.statusChecks,
      profileUnavailable: profileUnavailable ?? this.profileUnavailable,
    );
  }
}

abstract class OnboardingEvent {
  const OnboardingEvent();
}

class OnboardingStarted extends OnboardingEvent {
  const OnboardingStarted();
}

/// Loads the signed-in account's onboarding profile so the app can decide
/// between Home and resuming onboarding.
class OnboardingStatusRequested extends OnboardingEvent {
  const OnboardingStatusRequested();
}

class GoalSelected extends OnboardingEvent {
  const GoalSelected(this.goal);

  final String goal;
}

class ProfileMetricsUpdated extends OnboardingEvent {
  const ProfileMetricsUpdated({
    this.age,
    this.heightCm,
    this.weightKg,
    this.gender,
    this.activityLevel,
  });

  final int? age;
  final double? heightCm;
  final double? weightKg;
  final String? gender;
  final String? activityLevel;
}

class CustomTargetsUpdated extends OnboardingEvent {
  const CustomTargetsUpdated(this.targets);

  final NutritionTargets? targets;
}

class DietaryPreferenceToggled extends OnboardingEvent {
  const DietaryPreferenceToggled(this.value);

  final String value;
}

class FavoriteFoodToggled extends OnboardingEvent {
  const FavoriteFoodToggled(this.value);

  final String value;
}

class AllergyToggled extends OnboardingEvent {
  const AllergyToggled(this.value);

  final String value;
}

class OnboardingReset extends OnboardingEvent {
  const OnboardingReset();
}

class OnboardingDraftSaveRequested extends OnboardingEvent {
  const OnboardingDraftSaveRequested();
}

class OnboardingCompleted extends OnboardingEvent {
  const OnboardingCompleted();
}

/// Replaces the current profile atomically and persists the draft.
class OnboardingProfileUpdated extends OnboardingEvent {
  const OnboardingProfileUpdated(this.profile);

  final OnboardingProfile profile;
}

class _OnboardingExternalProfileSynced extends OnboardingEvent {
  const _OnboardingExternalProfileSynced(this.profile);

  final OnboardingProfile profile;
}

class OnboardingBloc extends Bloc<OnboardingEvent, OnboardingState> {
  OnboardingBloc({
    required OnboardingProfile initialProfile,
    required SaveOnboardingDraft saveDraft,
    required CompleteOnboarding complete,
    OnboardingRepository? repository,
  }) : _saveDraft = saveDraft,
       _complete = complete,
       _repository = repository,
       super(OnboardingState(profile: initialProfile)) {
    on<OnboardingStarted>(_onStarted);
    on<OnboardingStatusRequested>(_onStatusRequested);
    on<GoalSelected>(_onGoalSelected);
    on<ProfileMetricsUpdated>(_onProfileMetricsUpdated);
    on<CustomTargetsUpdated>(_onCustomTargetsUpdated);
    on<DietaryPreferenceToggled>(_onDietaryPreferenceToggled);
    on<FavoriteFoodToggled>(_onFavoriteFoodToggled);
    on<AllergyToggled>(_onAllergyToggled);
    on<OnboardingReset>(_onReset);
    on<OnboardingDraftSaveRequested>(_onSaveDraft);
    on<OnboardingCompleted>(_onComplete);
    on<OnboardingProfileUpdated>(_onProfileUpdated);
    on<_OnboardingExternalProfileSynced>(_onExternalSync);

    _profileSub = _repository?.profileChanges.listen((profile) {
      if (!isClosed) {
        add(_OnboardingExternalProfileSynced(profile));
      }
    });
  }

  final SaveOnboardingDraft _saveDraft;
  final CompleteOnboarding _complete;
  final OnboardingRepository? _repository;
  StreamSubscription<OnboardingProfile>? _profileSub;

  Future<void> _onStarted(
    OnboardingStarted event,
    Emitter<OnboardingState> emit,
  ) async {
    if (_repository != null) {
      await _repository.initialize();
      emit(state.copyWith(profile: _repository.draft));
    }
  }

  Future<void> _onStatusRequested(
    OnboardingStatusRequested event,
    Emitter<OnboardingState> emit,
  ) async {
    final repository = _repository;
    if (repository != null) {
      try {
        await repository.initialize();
        emit(
          state.copyWith(
            profile: repository.draft,
            statusChecks: state.statusChecks + 1,
            profileUnavailable: !repository.isProfileAvailable,
          ),
        );
        return;
      } catch (_) {
        // Fall through: report the current profile.
      }
    }
    emit(state.copyWith(statusChecks: state.statusChecks + 1));
  }

  void _onExternalSync(
    _OnboardingExternalProfileSynced event,
    Emitter<OnboardingState> emit,
  ) {
    emit(state.copyWith(profile: event.profile));
  }

  Future<void> _onGoalSelected(
    GoalSelected event,
    Emitter<OnboardingState> emit,
  ) => _update(
    state.profile.copyWith(goal: event.goal, clearCustomTargets: true),
    emit,
  );

  Future<void> _onProfileMetricsUpdated(
    ProfileMetricsUpdated event,
    Emitter<OnboardingState> emit,
  ) => _update(
    state.profile.copyWith(
      age: event.age,
      heightCm: event.heightCm,
      weightKg: event.weightKg,
      gender: event.gender,
      activityLevel: event.activityLevel,
      clearCustomTargets: true,
    ),
    emit,
  );

  Future<void> _onCustomTargetsUpdated(
    CustomTargetsUpdated event,
    Emitter<OnboardingState> emit,
  ) => _update(
    state.profile.copyWith(
      customTargets: event.targets,
      clearCustomTargets: event.targets == null,
    ),
    emit,
  );

  Future<void> _onDietaryPreferenceToggled(
    DietaryPreferenceToggled event,
    Emitter<OnboardingState> emit,
  ) {
    final next = {...state.profile.dietaryPreferences};
    if (event.value == 'No preference') {
      next
        ..clear()
        ..add(event.value);
    } else {
      next.remove('No preference');
      if (!next.add(event.value)) next.remove(event.value);
    }
    return _update(state.profile.copyWith(dietaryPreferences: next), emit);
  }

  Future<void> _onFavoriteFoodToggled(
    FavoriteFoodToggled event,
    Emitter<OnboardingState> emit,
  ) {
    final next = {...state.profile.favoriteFoods};
    if (!next.add(event.value)) next.remove(event.value);
    return _update(state.profile.copyWith(favoriteFoods: next), emit);
  }

  Future<void> _onAllergyToggled(
    AllergyToggled event,
    Emitter<OnboardingState> emit,
  ) {
    if (event.value == 'None') {
      return _update(
        state.profile.copyWith(allergies: {}, noAllergies: true),
        emit,
      );
    }

    final next = {...state.profile.allergies};
    if (!next.add(event.value)) next.remove(event.value);
    return _update(
      state.profile.copyWith(allergies: next, noAllergies: false),
      emit,
    );
  }

  Future<void> _onReset(
    OnboardingReset event,
    Emitter<OnboardingState> emit,
  ) async {
    const profile = OnboardingProfile();
    emit(const OnboardingState());
    if (_repository != null) {
      await _repository.reset();
    } else {
      await _saveDraft(profile);
    }
  }

  Future<void> _onSaveDraft(
    OnboardingDraftSaveRequested event,
    Emitter<OnboardingState> emit,
  ) async {
    emit(state.copyWith(status: OnboardingStatus.saving, message: null));
    try {
      await _saveDraft(state.profile);
      emit(state.copyWith(status: OnboardingStatus.editing, message: null));
    } catch (error) {
      emit(
        state.copyWith(
          status: OnboardingStatus.failure,
          message: error.toString(),
        ),
      );
    }
  }

  Future<void> _onComplete(
    OnboardingCompleted event,
    Emitter<OnboardingState> emit,
  ) async {
    emit(state.copyWith(status: OnboardingStatus.saving, message: null));
    try {
      final completedProfile = state.profile.copyWith(isCompleted: true);
      await _complete(completedProfile);
      emit(
        state.copyWith(
          profile: completedProfile,
          status: OnboardingStatus.completed,
          message: null,
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          status: OnboardingStatus.failure,
          message: error.toString(),
        ),
      );
    }
  }

  Future<void> _onProfileUpdated(
    OnboardingProfileUpdated event,
    Emitter<OnboardingState> emit,
  ) => _update(event.profile, emit);

  Future<void> _update(
    OnboardingProfile profile,
    Emitter<OnboardingState> emit,
  ) async {
    emit(state.copyWith(profile: profile, status: OnboardingStatus.editing));
    try {
      await _saveDraft(profile);
    } catch (error) {
      emit(
        state.copyWith(
          status: OnboardingStatus.failure,
          message: error.toString(),
        ),
      );
    }
  }

  @override
  Future<void> close() {
    _profileSub?.cancel();
    return super.close();
  }
}
