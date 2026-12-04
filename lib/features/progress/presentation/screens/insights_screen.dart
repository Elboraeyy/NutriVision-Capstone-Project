import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_floating_navigation_bar.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../domain/entities/nutrient_comparison.dart';
import '../../domain/entities/progress_snapshot.dart';
import '../bloc/progress_bloc.dart';
import '../widgets/progress_scroll_frame.dart';
import '../widgets/progress_widgets.dart';
import '../../../../core/utils/calendar_days.dart';
import '../../../../core/widgets/app_motion.dart';

/// Insights (Figma "Insights", 206:6202, route `insights`): today's (or the
/// period's average) nutrition against the targets, a next-meal idea, the
/// logging pattern and a note on the numbers. The period pill switches the
/// shared [ProgressBloc] range.
class InsightsScreen extends StatelessWidget {
  const InsightsScreen({super.key});

  /// Header backdrop height below the status bar (the 216 Figma header).
  static const double headerHeight = 170;

  static int _days(ProgressRange range) => switch (range) {
    ProgressRange.today => 1,
    ProgressRange.last7Days => 7,
    ProgressRange.last30Days => 30,
  };

  static String _rangeName(ProgressRange range) => switch (range) {
    ProgressRange.today => 'Today',
    ProgressRange.last7Days => 'Last 7 days',
    ProgressRange.last30Days => 'Last 30 days',
  };

  /// "Nov 23–29 · Last 7 days".
  static String periodLabel(ProgressRange range, DateTime today) {
    final start = CalendarDays.add(today, -(_days(range) - 1));
    return '${progressDateSpan(start, today)} · ${_rangeName(range)}';
  }

  void _goBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else {
      router?.go('/progress');
    }
  }

  void _onNavSelected(BuildContext context, int index) {
    final router = GoRouter.maybeOf(context);
    switch (index) {
      case 0:
        router?.go('/home');
      case 1:
        router?.go('/meal-plan');
      case 2:
        router?.go('/discover');
      case 3:
        router?.go('/progress');
      case 4:
        router?.go('/profile');
    }
  }

  void _openPeriodPicker(BuildContext context, ProgressRange current) {
    final today = DateTime.now();
    final bloc = context.read<ProgressBloc>();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cream,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppResponsive.value(context, 28)),
        ),
      ),
      builder: (sheetContext) {
        double v(double base) => AppResponsive.value(sheetContext, base);
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(v(20), 0, v(20), v(16)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'Choose a period',
                    style: TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: AppResponsive.font(sheetContext, 18),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                SizedBox(height: v(12)),
                for (final range in ProgressRange.values)
                  Padding(
                    padding: EdgeInsets.only(bottom: v(8)),
                    child: Semantics(
                      selected: range == current,
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(v(18)),
                        ),
                        tileColor: range == current
                            ? AppColors.softGreen
                            : AppColors.surfaceGreen,
                        title: Text(
                          periodLabel(range, today),
                          style: TextStyle(
                            color: AppColors.darkGreen,
                            fontSize: AppResponsive.font(sheetContext, 15),
                            fontWeight: range == current
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                        trailing: range == current
                            ? const Icon(
                                Icons.check_circle_rounded,
                                color: AppColors.darkGreen,
                              )
                            : null,
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          if (range != current) {
                            bloc.add(ProgressRangeChanged(range));
                          }
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: BlocBuilder<ProgressBloc, ProgressState>(
        builder: (context, state) => ProgressScrollFrame(
          comparisons: state.snapshot?.comparisons ?? const [],
          header: ProgressTabHeader(
            title: 'Nutrition insights.',
            subtitle: 'Small, practical steps. No guesswork.',
            bodyHeight: headerHeight,
            backLabel: 'Progress',
            onBack: () => _goBack(context),
            onProfileTap: () => _onNavSelected(context, 4),
            bottom: InsightsPeriodPill(
              label: periodLabel(state.selectedRange, DateTime.now()),
              onTap: () => _openPeriodPicker(context, state.selectedRange),
            ),
          ),
          body: (controller, pinnable) =>
              _buildBody(context, state, controller, pinnable),
          navigation: Positioned(
            left: AppResponsive.value(context, 14),
            right: AppResponsive.value(context, 14),
            bottom: AppFloatingNavigationBar.bottomOffset(context),
            child: AppFloatingNavigationBar(
              selectedIndex: 3,
              onSelected: (index) => _onNavSelected(context, index),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    ProgressState state,
    ScrollController controller,
    Widget Function(Widget card) pinnable,
  ) {
    double v(double base) => AppResponsive.value(context, base);
    final today = DateTime.now();
    final range = state.selectedRange;
    final snapshot = state.snapshot;
    final ready =
        snapshot != null &&
        snapshot.range == range &&
        state.status != ProgressStatus.loading;
    final failed = !ready && state.status == ProgressStatus.failure;

    final Widget content;
    if (ready) {
      content = _buildCards(context, snapshot, today, pinnable);
    } else if (failed) {
      content = Container(
        padding: EdgeInsets.all(v(20)),
        decoration: BoxDecoration(
          color: AppColors.surfaceGreen,
          borderRadius: BorderRadius.circular(v(30)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Couldn’t load your insights',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 16),
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: v(8)),
            TextButton(
              onPressed: () =>
                  context.read<ProgressBloc>().add(ProgressRangeChanged(range)),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.darkGreen,
                minimumSize: Size(0, v(44)),
              ),
              child: Text(
                'Try again',
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 14),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    } else {
      content = Padding(
        padding: EdgeInsets.all(v(32)),
        child: const Center(
          child: CircularProgressIndicator(color: AppColors.green),
        ),
      );
    }

    return SingleChildScrollView(
      controller: controller,
      padding: EdgeInsets.only(
        bottom: AppFloatingNavigationBar.bottomOffset(context) + v(96),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Room for the header, fixed above the page.
          SizedBox(
            height: AppOverlayScaffold.contentTop(context, headerHeight),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(v(20), v(12), v(20), 0),
            child: content,
          ),
        ],
      ),
    );
  }

  Widget _buildCards(
    BuildContext context,
    ProgressSnapshot snapshot,
    DateTime today,
    Widget Function(Widget card) pinnable,
  ) {
    double v(double base) => AppResponsive.value(context, base);
    final isToday = snapshot.range == ProgressRange.today;
    final days = _days(snapshot.range);
    final windowStart = CalendarDays.add(today, -(days - 1));
    final patternSpan = progressDateSpan(
      CalendarDays.add(today, -(isToday ? 6 : days - 1)),
      today,
    );
    final pattern = snapshot.pattern;
    final router = GoRouter.maybeOf(context);
    final suggestion = snapshot.suggestion;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pinnable(
          TodayNutritionCard(
            comparisons: List<NutrientComparison>.of(snapshot.comparisons),
            title: isToday
                ? 'Today vs. your targets'
                : 'Daily average vs. your targets',
            chipLabel: progressDateSpan(isToday ? today : windowStart, today),
            dateLabel: isToday
                ? 'Based only on today’s logged food, not an average for the '
                      'week.'
                : snapshot.dataScopeLabel,
            valueSuffix: isToday ? 'logged' : 'avg / day',
            showRemaining: true,
            footnote: isToday
                ? 'Filled bars = logged amounts. Full tracks = your daily '
                      'targets. Values are labeled in kcal or g.'
                : 'Filled bars = average per logged day. Full tracks = your '
                      'daily targets. Values are labeled in kcal or g.',
          ),
        ),
        ...AppEntrance.list(startIndex: 1, [
          SizedBox(height: v(20)),
          NextMealIdeaCard(
            contextLabel: isToday ? 'Today only' : 'Based on your average',
            suggestion: suggestion,
            onAction: router == null
                ? null
                : () => router.goNamed(suggestion.targetRouteName),
          ),
          SizedBox(height: v(20)),
          NutritionTipsSection(
            tips: snapshot.tips,
            onOpenRecipe: (id) => router?.pushNamed(
              'recipe-details',
              queryParameters: {'id': id},
            ),
            onOpenRoute: (name) => name == 'home'
                ? router?.goNamed(name)
                : router?.pushNamed(name),
            onAskAi: (prompt) =>
                router?.pushNamed('ai-chat', queryParameters: {'q': prompt}),
          ),
          if (snapshot.tips.isNotEmpty) SizedBox(height: v(8)),
          InsightsPatternCard(
            title: pattern.hasEnoughData
                ? pattern.title
                : 'Patterns need more time',
            coverage: '$patternSpan · ${pattern.coverageLabel}',
            description: pattern.description,
          ),
          SizedBox(height: v(24)),
          InsightsNoteSection(
            body:
                'Food nutrition may include estimates. Suggested meals '
                'aren’t logged food and don’t count toward these totals. '
                'Targets are your current settings.'
                '${isToday ? '' : ' ${snapshot.transparencyDescription}'}',
          ),
        ]),
      ],
    );
  }
}
