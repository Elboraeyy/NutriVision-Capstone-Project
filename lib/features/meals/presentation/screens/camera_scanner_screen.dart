import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../bloc/meals_bloc.dart';
import '../widgets/camera_scanner_widgets.dart';
import '../../../../core/widgets/app_flow_header.dart';

/// Thin route screen for scanning a meal using the camera or gallery.
class CameraScannerScreen extends StatelessWidget {
  const CameraScannerScreen({
    super.key,
    this.onBack,
    this.onChoosePhoto,
    this.onTakePhoto,
  });

  final VoidCallback? onBack;
  final VoidCallback? onChoosePhoto;
  final VoidCallback? onTakePhoto;

  static const double _headerHeight = AppFlowHeader.height;

  void _openAnalyzing(BuildContext context, String sourceLabel) {
    try {
      context.read<MealsBloc>().add(
        MealScanDraftPrepared(sourceLabel: sourceLabel),
      );
    } catch (_) {
      // Allows isolated widget tests without a MealsBloc provider.
    }
    GoRouter.maybeOf(context)?.pushNamed('meal-analyzing');
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: AppOverlayScaffold(
        header: AppFlowHeader(
          title: 'Scan your meal',
          subtitle: 'A quick photo. A clearer food diary.',
          onBack: onBack ?? () => Navigator.maybePop(context),
        ),
        body: _CameraScannerBody(
          headerHeight: _headerHeight,
          onChoosePhoto:
              onChoosePhoto ?? () => _openAnalyzing(context, 'gallery'),
          onTakePhoto: onTakePhoto ?? () => _openAnalyzing(context, 'camera'),
        ),
      ),
    );
  }
}

class _CameraScannerBody extends StatelessWidget {
  const _CameraScannerBody({
    required this.headerHeight,
    required this.onChoosePhoto,
    required this.onTakePhoto,
  });

  final double headerHeight;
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
          const ScannerViewfinder(),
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
