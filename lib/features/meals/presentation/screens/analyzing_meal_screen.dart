import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_flow_header.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../domain/entities/meal_scan_exception.dart';
import '../bloc/meal_scan_bloc.dart';
import '../bloc/meals_bloc.dart';
import '../widgets/analyzing_meal_widgets.dart';
import '../widgets/meal_scan_texts.dart';

/// Thin route screen shown while a captured or chosen meal photo is analyzed
/// by the AI service. When the estimate is ready the review screen opens by
/// itself; a failure returns to the scanner with a message.
class AnalyzingMealScreen extends StatefulWidget {
  const AnalyzingMealScreen({super.key, this.onCancel, this.onContinue});

  final VoidCallback? onCancel;
  final VoidCallback? onContinue;

  static const double _headerHeight = AppFlowHeader.height;

  @override
  State<AnalyzingMealScreen> createState() => _AnalyzingMealScreenState();
}

class _AnalyzingMealScreenState extends State<AnalyzingMealScreen> {
  /// The finished estimate is handed to the meals flow once, and a failure
  /// closes the screen once.
  bool _delivered = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    // The analysis can finish before this screen is built; handle that state
    // too, not only later changes.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final bloc = _maybeScanBloc();
      if (!mounted || bloc == null) return;
      if (bloc.state.status == MealScanStatus.idle) {
        // Nothing is being analyzed any more (the scanner already reported
        // a failure or the scan was reset): go back.
        Navigator.maybePop(context);
        return;
      }
      _onScanChanged(context, bloc.state);
    });
  }

  MealScanBloc? _maybeScanBloc() {
    try {
      return context.read<MealScanBloc>();
    } catch (_) {
      return null;
    }
  }

  void _handleCancel(BuildContext context) {
    if (widget.onCancel != null) {
      widget.onCancel!();
      return;
    }
    try {
      context.read<MealsBloc>().add(const MealDraftCleared());
    } catch (_) {}
    _maybeScanBloc()?.add(const MealScanReset());
    Navigator.maybePop(context);
  }

  void _onScanChanged(BuildContext context, MealScanState state) {
    switch (state.status) {
      case MealScanStatus.done:
        final scanned = state.scanned;
        if (scanned == null || _delivered) return;
        _delivered = true;
        try {
          context.read<MealsBloc>().add(
            MealScanResultReady(scanned, photoBytes: state.photo?.bytes),
          );
        } catch (_) {
          // Standalone widget tests without MealsBloc.
        }
        // Open the review by itself, in place of this screen, so going back
        // from the review returns to the scanner. The button below stays as
        // a fallback.
        if (widget.onContinue == null) {
          GoRouter.maybeOf(context)?.pushReplacementNamed(
            'meal-review',
            queryParameters: const {'mode': 'scan'},
          );
        }
      case MealScanStatus.failure:
        if (_failed) return;
        _failed = true;
        AppToast.show(
          context,
          message: mealScanFailureMessage(
            state.failure ?? MealScanFailure.unavailable,
          ),
          type: AppToastType.error,
        );
        _maybeScanBloc()?.add(const MealScanReset());
        Navigator.maybePop(context);
      case MealScanStatus.idle:
      case MealScanStatus.needsConsent:
      case MealScanStatus.picking:
      case MealScanStatus.analyzing:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scanBloc = _maybeScanBloc();
    Widget screen = AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: AppOverlayScaffold(
        header: AppFlowHeader(
          title: 'A closer look',
          subtitle: 'Getting to know your meal.',
          onBack: () => _handleCancel(context),
        ),
        body: _AnalyzingBody(
          headerHeight: AnalyzingMealScreen._headerHeight,
          onContinue: widget.onContinue,
          onCancel: () => _handleCancel(context),
        ),
      ),
    );
    if (scanBloc != null) {
      screen = BlocListener<MealScanBloc, MealScanState>(
        listenWhen: (previous, current) => previous.status != current.status,
        listener: _onScanChanged,
        child: screen,
      );
    }
    return screen;
  }
}

class _AnalyzingBody extends StatelessWidget {
  const _AnalyzingBody({
    required this.headerHeight,
    required this.onContinue,
    required this.onCancel,
  });

  final double headerHeight;
  final VoidCallback? onContinue;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final topPadding =
        AppOverlayScaffold.contentTop(context, headerHeight) +
        AppResponsive.value(context, 20);
    final radius = BorderRadius.circular(AppResponsive.value(context, 30));
    final imageHeight = AppResponsive.value(context, 260);

    // The user's own photo, kept in memory by MealScanBloc; a stock picture
    // is shown only when there is no photo (isolated previews).
    Uint8List? photo;
    MealScanStatus? status;
    try {
      photo = context.select((MealScanBloc bloc) => bloc.state.photo?.bytes);
      status = context.select((MealScanBloc bloc) => bloc.state.status);
    } catch (_) {}

    Widget placeholder() => Container(
      height: imageHeight,
      color: AppColors.softGreen,
      alignment: Alignment.center,
      child: Icon(
        Icons.restaurant_rounded,
        size: AppResponsive.value(context, 54),
        color: AppColors.green,
      ),
    );

    final image = photo != null
        ? Image.memory(
            photo,
            width: double.infinity,
            height: imageHeight,
            fit: BoxFit.cover,
            semanticLabel: 'Meal photo being analyzed',
            errorBuilder: (_, _, _) => placeholder(),
          )
        : placeholder();

    // With a scan in progress the button waits for the estimate; without a
    // MealScanBloc (previews and tests) it is always available.
    final canContinue = status == null || status == MealScanStatus.done;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppResponsive.value(context, 20),
        topPadding,
        AppResponsive.value(context, 20),
        AppResponsive.value(context, 32),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(borderRadius: radius, child: image),
          SizedBox(height: AppResponsive.value(context, 24)),
          const AnalyzingStatusCard(),
          SizedBox(height: AppResponsive.value(context, 24)),
          AnalyzingActionButton(
            label: 'Continue to review',
            primary: true,
            onPressed: !canContinue
                ? null
                : (onContinue ??
                      // Review and correct the AI estimate before saving.
                      () => GoRouter.maybeOf(context)?.pushNamed(
                        'meal-review',
                        queryParameters: const {'mode': 'scan'},
                      )),
          ),
          SizedBox(height: AppResponsive.value(context, 12)),
          AnalyzingActionButton(label: 'Cancel analysis', onPressed: onCancel),
          SizedBox(height: AppResponsive.value(context, 12)),
          Text(
            'Nothing has been added to your diary.',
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
