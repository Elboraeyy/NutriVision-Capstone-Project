import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../domain/entities/meal_photo.dart';
import '../../domain/entities/meal_scan_exception.dart';
import '../bloc/meal_scan_bloc.dart';
import '../widgets/meal_scan_texts.dart';
import '../widgets/camera_scanner_widgets.dart';
import '../widgets/live_camera_viewfinder.dart';
import '../../../../core/widgets/app_flow_header.dart';

/// Thin route screen for scanning a meal using the camera or gallery.
///
/// A chosen photo is analyzed by the AI service (after the user allowed it
/// once); the Analyzing screen opens while that runs.
class CameraScannerScreen extends StatefulWidget {
  const CameraScannerScreen({
    super.key,
    this.onBack,
    this.onChoosePhoto,
    this.onTakePhoto,
  });

  final VoidCallback? onBack;
  final VoidCallback? onChoosePhoto;
  final VoidCallback? onTakePhoto;

  @override
  State<CameraScannerScreen> createState() => _CameraScannerScreenState();
}

class _CameraScannerScreenState extends State<CameraScannerScreen> {
  static const double _headerHeight = AppFlowHeader.height;

  /// Takes the photo from the live viewfinder.
  final MealCameraHandle _camera = MealCameraHandle();

  /// Take photo: from the live camera in the app when it runs, otherwise the
  /// system camera.
  Future<void> _takePhoto(BuildContext context) async {
    if (!_camera.isReady) {
      _request(context, MealPhotoSource.camera);
      return;
    }
    try {
      final photo = await _camera.capture();
      if (!context.mounted) return;
      context.read<MealScanBloc>().add(MealScanPhotoProvided(photo));
    } on MealScanException catch (error) {
      if (!context.mounted) return;
      AppToast.show(
        context,
        message: mealScanFailureMessage(error.failure),
        type: AppToastType.error,
      );
    } catch (_) {
      // Isolated widget tests without a MealScanBloc provider.
    }
  }

  void _request(BuildContext context, MealPhotoSource source) {
    try {
      context.read<MealScanBloc>().add(MealScanRequested(source));
    } catch (_) {
      // Allows isolated widget tests without a MealScanBloc provider.
    }
  }

  Future<void> _onScanChanged(BuildContext context, MealScanState state) async {
    final bloc = context.read<MealScanBloc>();
    switch (state.status) {
      case MealScanStatus.needsConsent:
        final allowed = await showMealPhotoConsentDialog(context);
        if (!context.mounted) return;
        bloc.add(MealScanConsentAnswered(allowed: allowed ?? false));
      case MealScanStatus.analyzing:
        GoRouter.maybeOf(context)?.pushNamed('meal-analyzing');
      case MealScanStatus.failure:
        // Failures after the Analyzing screen opened are shown there.
        if (ModalRoute.of(context)?.isCurrent ?? false) {
          AppToast.show(
            context,
            message: mealScanFailureMessage(
              state.failure ?? MealScanFailure.unavailable,
            ),
            type: AppToastType.error,
          );
          bloc.add(const MealScanReset());
        }
      case MealScanStatus.idle:
      case MealScanStatus.picking:
      case MealScanStatus.done:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget screen = AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: AppOverlayScaffold(
        header: AppFlowHeader(
          title: 'Scan your meal',
          subtitle: 'A quick photo. A clearer food diary.',
          onBack: widget.onBack ?? () => Navigator.maybePop(context),
        ),
        body: _CameraScannerBody(
          headerHeight: _headerHeight,
          camera: _camera,
          onChoosePhoto:
              widget.onChoosePhoto ??
              () => _request(context, MealPhotoSource.gallery),
          onTakePhoto: widget.onTakePhoto ?? () => _takePhoto(context),
        ),
      ),
    );
    try {
      context.read<MealScanBloc>();
      screen = BlocListener<MealScanBloc, MealScanState>(
        listenWhen: (previous, current) => previous.status != current.status,
        listener: _onScanChanged,
        child: screen,
      );
    } catch (_) {
      // Isolated widget tests without a MealScanBloc provider.
    }
    return screen;
  }
}

class _CameraScannerBody extends StatelessWidget {
  const _CameraScannerBody({
    required this.headerHeight,
    required this.camera,
    required this.onChoosePhoto,
    required this.onTakePhoto,
  });

  final double headerHeight;
  final MealCameraHandle camera;
  final VoidCallback onChoosePhoto;
  final VoidCallback onTakePhoto;

  @override
  Widget build(BuildContext context) {
    final topPadding =
        AppOverlayScaffold.contentTop(context, headerHeight) +
        AppResponsive.value(context, 20);
    final gap = SizedBox(height: AppResponsive.value(context, 16));

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppResponsive.value(context, 20),
        topPadding,
        AppResponsive.value(context, 20),
        AppResponsive.value(context, 32),
      ),
      child: Column(
        children: [
          LiveCameraViewfinder(handle: camera),
          gap,
          Text(
            'Keep the whole meal in view',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 16),
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 4)),
          Text(
            'Good light helps us estimate portions.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 13),
              height: 1.5,
            ),
          ),
          gap,
          ScannerCaptureControls(
            onChoosePhoto: onChoosePhoto,
            onTakePhoto: onTakePhoto,
          ),
          gap,
          Text(
            "You'll review everything before saving.",
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 12),
            ),
          ),
        ],
      ),
    );
  }
}
