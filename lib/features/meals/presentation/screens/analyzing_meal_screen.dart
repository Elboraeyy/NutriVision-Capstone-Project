import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../bloc/meals_bloc.dart';
import '../widgets/analyzing_meal_widgets.dart';
import '../../../../core/widgets/app_flow_header.dart';

/// Thin route screen shown while an uploaded or captured meal photo is analyzed.
class AnalyzingMealScreen extends StatefulWidget {
  const AnalyzingMealScreen({super.key, this.onCancel, this.onContinue});

  final VoidCallback? onCancel;
  final VoidCallback? onContinue;

  static const double _headerHeight = AppFlowHeader.height;

  @override
  State<AnalyzingMealScreen> createState() => _AnalyzingMealScreenState();
}

class _AnalyzingMealScreenState extends State<AnalyzingMealScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        final bloc = context.read<MealsBloc>();
        if (bloc.state.draft == null) {
          bloc.add(const MealScanDraftPrepared());
        }
      } catch (_) {
        // Standalone widget tests without MealsBloc.
      }
    });
  }

  void _handleCancel(BuildContext context) {
    if (widget.onCancel != null) {
      widget.onCancel!();
      return;
    }
    try {
      context.read<MealsBloc>().add(const MealDraftCleared());
    } catch (_) {}
    Navigator.maybePop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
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
    String imageUrl =
        'https://images.unsplash.com/photo-1547592180-85f173990554'
        '?auto=format&fit=crop&w=900&q=85';
    try {
      final draftUrl = context.select(
        (MealsBloc bloc) => bloc.state.draft?.imageUrl,
      );
      if (draftUrl != null && draftUrl.isNotEmpty) {
        imageUrl = draftUrl;
      }
    } catch (_) {}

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
          ClipRRect(
            borderRadius: radius,
            child: Image.network(
              imageUrl,
              width: double.infinity,
              height: imageHeight,
              fit: BoxFit.cover,
              semanticLabel: 'Meal photo being analyzed',
              errorBuilder: (_, _, _) {
                return Container(
                  height: imageHeight,
                  color: AppColors.softGreen,
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.restaurant_rounded,
                    size: AppResponsive.value(context, 54),
                    color: AppColors.green,
                  ),
                );
              },
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 24)),
          const AnalyzingStatusCard(),
          SizedBox(height: AppResponsive.value(context, 24)),
          // Not in Figma (which shows only the in-progress state): there is
          // no real analysis to finish, so this keeps the flow moving.
          AnalyzingActionButton(
            label: 'Continue to review',
            primary: true,
            onPressed:
                onContinue ??
                // Figma flow: review and correct the AI results first.
                () => GoRouter.maybeOf(context)?.pushNamed(
                  'meal-review',
                  queryParameters: const {'mode': 'scan'},
                ),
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
