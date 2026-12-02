import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/meal_photo.dart';
import '../../domain/entities/meal_scan_exception.dart';
import '../../domain/entities/scanned_meal.dart';
import '../../domain/usecases/analyze_meal_photo.dart';
import '../../domain/usecases/get_meal_photo_consent.dart';
import '../../domain/usecases/pick_meal_photo.dart';
import '../../domain/usecases/set_meal_photo_consent.dart';

enum MealScanStatus {
  idle,

  /// The user has not yet allowed sending the photo to the AI service.
  needsConsent,
  picking,
  analyzing,
  done,
  failure,
}

class MealScanState {
  const MealScanState({
    this.status = MealScanStatus.idle,
    this.photo,
    this.scanned,
    this.failure,
    this.pendingSource,
  });

  final MealScanStatus status;

  /// The photo being analyzed or analyzed; kept in memory only.
  final MealPhoto? photo;
  final ScannedMeal? scanned;
  final MealScanFailure? failure;

  /// The source waiting for the user's answer to the consent question.
  final MealPhotoSource? pendingSource;
}

sealed class MealScanEvent {
  const MealScanEvent();
}

/// The user chose the camera or the photo library.
final class MealScanRequested extends MealScanEvent {
  const MealScanRequested(this.source);

  final MealPhotoSource source;
}

/// The user answered the "send this photo to the AI service?" question.
final class MealScanConsentAnswered extends MealScanEvent {
  const MealScanConsentAnswered({required this.allowed});

  final bool allowed;
}

/// Back to the start (a scan finished, failed, or was cancelled).
final class MealScanReset extends MealScanEvent {
  const MealScanReset();
}

/// Photo scan: pick a photo, ask once for permission to send it to the AI
/// service, analyze it, and report the estimated meal or why it failed.
class MealScanBloc extends Bloc<MealScanEvent, MealScanState> {
  MealScanBloc({
    required PickMealPhoto pickMealPhoto,
    required AnalyzeMealPhoto analyzeMealPhoto,
    required GetMealPhotoConsent getConsent,
    required SetMealPhotoConsent setConsent,
  }) : _pick = pickMealPhoto,
       _analyze = analyzeMealPhoto,
       _getConsent = getConsent,
       _setConsent = setConsent,
       super(const MealScanState()) {
    on<MealScanRequested>(_onRequested);
    on<MealScanConsentAnswered>(_onConsent);
    on<MealScanReset>((event, emit) => emit(const MealScanState()));
  }

  final PickMealPhoto _pick;
  final AnalyzeMealPhoto _analyze;
  final GetMealPhotoConsent _getConsent;
  final SetMealPhotoConsent _setConsent;

  bool get _busy =>
      state.status == MealScanStatus.picking ||
      state.status == MealScanStatus.analyzing;

  Future<void> _onRequested(
    MealScanRequested event,
    Emitter<MealScanState> emit,
  ) async {
    if (_busy) return;
    if (await _getConsent() != true) {
      emit(
        MealScanState(
          status: MealScanStatus.needsConsent,
          pendingSource: event.source,
        ),
      );
      return;
    }
    await _run(event.source, emit);
  }

  Future<void> _onConsent(
    MealScanConsentAnswered event,
    Emitter<MealScanState> emit,
  ) async {
    final source = state.pendingSource;
    if (state.status != MealScanStatus.needsConsent || source == null) return;
    if (!event.allowed) {
      // "Not now": nothing is stored, so the question comes back next time.
      emit(const MealScanState());
      return;
    }
    await _setConsent(true);
    await _run(source, emit);
  }

  Future<void> _run(MealPhotoSource source, Emitter<MealScanState> emit) async {
    emit(const MealScanState(status: MealScanStatus.picking));
    try {
      final photo = await _pick(source);
      if (photo == null) {
        emit(const MealScanState());
        return;
      }
      emit(MealScanState(status: MealScanStatus.analyzing, photo: photo));
      final scanned = await _analyze(photo);
      emit(
        MealScanState(
          status: MealScanStatus.done,
          photo: photo,
          scanned: scanned,
        ),
      );
    } on MealScanException catch (error) {
      emit(
        MealScanState(
          status: MealScanStatus.failure,
          photo: state.photo,
          failure: error.failure,
        ),
      );
    } on Object {
      emit(
        MealScanState(
          status: MealScanStatus.failure,
          photo: state.photo,
          failure: MealScanFailure.unavailable,
        ),
      );
    }
  }
}
