import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../meals/presentation/bloc/meals_bloc.dart';
import '../../../recommendations/presentation/bloc/recommendations_bloc.dart';
import '../../../water_tracker/presentation/bloc/water_bloc.dart';
import '../bloc/profile_bloc.dart';
import '../widgets/privacy_data_widgets.dart';
import '../widgets/profile_widgets.dart';

/// Privacy & Data Management screen matching Figma node 185:4986.
class PrivacyDataScreen extends StatefulWidget {
  const PrivacyDataScreen({super.key});

  @override
  State<PrivacyDataScreen> createState() => _PrivacyDataScreenState();
}

class _PrivacyDataScreenState extends State<PrivacyDataScreen> {
  bool _showDeleteConfirm = false;
  bool _acknowledgeDelete = false;
  bool _openingExport = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        final bloc = context.read<ProfileBloc>();
        if (bloc.state.status == ProfileStatus.initial) {
          bloc.add(const ProfileStarted());
        }
      } catch (_) {}
    });
  }

  int _mealsCount(BuildContext context) {
    try {
      return BlocProvider.of<MealsBloc>(
        context,
        listen: true,
      ).state.meals.length;
    } catch (_) {
      return 0;
    }
  }

  int _savedRecipesCount(BuildContext context) {
    try {
      return BlocProvider.of<RecommendationsBloc>(
        context,
        listen: true,
      ).state.savedRecipes.length;
    } catch (_) {
      return 0;
    }
  }

  int _todayWaterMl(BuildContext context) {
    try {
      return BlocProvider.of<WaterBloc>(
        context,
        listen: true,
      ).state.water.consumedMl;
    } catch (_) {
      return 0;
    }
  }

  Future<void> _showExportDialog(Map<String, dynamic> snapshot) async {
    final pretty = const JsonEncoder.withIndent('  ').convert(snapshot);
    await showDialog<void>(
      context: context,
      builder: (dlgCtx) {
        return AlertDialog(
          backgroundColor: AppColors.cream,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            'Your NutriVision export',
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(dlgCtx, 17),
              fontWeight: FontWeight.w800,
            ),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderGreen),
                ),
                child: SelectableText(
                  pretty,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: AppColors.darkGreen,
                  ),
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: pretty));
                Navigator.of(dlgCtx).pop();
                AppToast.show(
                  context,
                  message: 'Export JSON copied to clipboard.',
                  type: AppToastType.success,
                );
              },
              child: const Text(
                'Copy JSON',
                style: TextStyle(color: AppColors.darkGreen),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dlgCtx).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.green,
                foregroundColor: Colors.white,
              ),
              child: const Text('Done'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final mealsCount = _mealsCount(context);
    final savedCount = _savedRecipesCount(context);
    final waterMl = _todayWaterMl(context);
    final headerHeight = AppOverlayScaffold.contentTop(
      context,
      PrivacyDataHeader.baseHeight,
    );
    final overlap = AppResponsive.value(
      context,
      PrivacyDataHeader.overlapDepth,
    );
    final cardHeight = AppResponsive.value(
      context,
      ViewYourDataCard.baseHeight,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: BlocConsumer<ProfileBloc, ProfileState>(
        listener: (context, state) {
          if (state.errorMessage != null) {
            _openingExport = false;
            AppToast.show(
              context,
              message: state.errorMessage!,
              type: AppToastType.error,
            );
          } else if (_openingExport && state.exportedSnapshot != null) {
            _openingExport = false;
            _showExportDialog(state.exportedSnapshot!);
          } else if (state.feedbackMessage != null &&
              state.feedbackMessage!.toLowerCase().contains('cleared')) {
            AppToast.show(
              context,
              message: state.feedbackMessage!,
              type: AppToastType.success,
            );
          }
        },
        builder: (context, state) {
          final settings = state.settings;

          return AppOverlayScaffold(
            header: PrivacyDataHeader(
              onBack: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.goNamed('profile');
                }
              },
            ),
            foregrounds: [
              Positioned(
                top: headerHeight - overlap,
                left: AppResponsive.value(context, 20),
                right: AppResponsive.value(context, 20),
                child: ViewYourDataCard(
                  summarySubtitle:
                      '$mealsCount logged meals · $savedCount saved recipes · $waterMl ml',
                  onOpenFoodDiary: () => context.pushNamed('food-diary'),
                ),
              ),
              const ProfileFloatingNavBar(),
            ],
            body: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                AppResponsive.value(context, 20),
                headerHeight +
                    cardHeight -
                    overlap +
                    AppResponsive.value(context, 16),
                AppResponsive.value(context, 20),
                AppResponsive.value(context, 115),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PrivacyAndAiDataCard(
                    allowAiContext: settings.allowAiContext,
                    shareAnonymousAnalytics: settings.shareAnonymousAnalytics,
                    onToggleAiContext: (v) {
                      context.read<ProfileBloc>().add(
                        ProfileSettingsUpdated(
                          settings.copyWith(allowAiContext: v),
                        ),
                      );
                    },
                    onToggleDiagnostics: (v) {
                      context.read<ProfileBloc>().add(
                        ProfileSettingsUpdated(
                          settings.copyWith(shareAnonymousAnalytics: v),
                        ),
                      );
                    },
                  ),
                  SizedBox(height: AppResponsive.value(context, 16)),
                  ManageAccountDataCard(
                    showDeleteConfirm: _showDeleteConfirm,
                    isDeletionConfirmed: _acknowledgeDelete,
                    onToggleDeleteConfirm: () {
                      setState(() {
                        _showDeleteConfirm = !_showDeleteConfirm;
                        if (!_showDeleteConfirm) _acknowledgeDelete = false;
                      });
                    },
                    onRequestDataExport: () {
                      _openingExport = true;
                      context.read<ProfileBloc>().add(
                        const ProfileExportRequested(),
                      );
                    },
                    onDeletionConfirmationChanged: (v) {
                      setState(() => _acknowledgeDelete = v);
                    },
                    onCancelDeletion: () {
                      setState(() {
                        _showDeleteConfirm = false;
                        _acknowledgeDelete = false;
                      });
                    },
                    onConfirmDeleteLogs: () {
                      context.read<ProfileBloc>().add(
                        const ProfileClearDataRequested(),
                      );
                      setState(() {
                        _showDeleteConfirm = false;
                        _acknowledgeDelete = false;
                      });
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
