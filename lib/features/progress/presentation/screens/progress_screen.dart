import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_floating_navigation_bar.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../auth/presentation/bloc/auth_session_bloc.dart';
import '../../domain/entities/nutrient_comparison.dart';
import '../../domain/entities/progress_snapshot.dart';
import '../bloc/progress_bloc.dart';
import '../widgets/progress_scroll_frame.dart';
import '../widgets/progress_widgets.dart';
import '../../../../core/widgets/app_motion.dart';

/// Progress tab (Figma "Progress", 206:6306): today's nutrition against the
/// targets and the current week. It always shows the `today` range; Insights
/// owns the other ranges.
///
/// The header scrolls with the cards (the Today's nutrition card is too tall
/// to float on small phones); a green strip stays behind the status bar.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  bool _requestedToday = false;

  ProgressBloc get _bloc => context.read<ProgressBloc>();

  /// Asks for today's data when the visible snapshot is another range (for
  /// example after Insights showed 7 days), but never while Insights is on
  /// top, so the two screens don't fight over the range.
  void _ensureToday(ProgressState state) {
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    if (!isCurrent || state.status == ProgressStatus.loading) return;
    if (state.selectedRange == ProgressRange.today) {
      _requestedToday = false;
      return;
    }
    if (_requestedToday) return;
    _requestedToday = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _bloc.add(const ProgressRangeChanged(ProgressRange.today));
    });
  }

  String? _firstName(BuildContext context) {
    try {
      final name = BlocProvider.of<AuthSessionBloc>(
        context,
        listen: true,
      ).state.user?.name.trim();
      if (name == null || name.isEmpty) return null;
      return name.split(RegExp(r'\s+')).first;
    } on FlutterError {
      return null; // No session state above (isolated tests).
    }
  }

  void _onNavSelected(int index) {
    final router = GoRouter.maybeOf(context);
    switch (index) {
      case 0:
        router?.go('/home');
      case 1:
        router?.go('/meal-plan');
      case 2:
        router?.go('/discover');
      case 4:
        router?.go('/profile');
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = _firstName(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: BlocBuilder<ProgressBloc, ProgressState>(
        builder: (context, state) {
          _ensureToday(state);
          final snapshot = state.snapshot;
          return ProgressScrollFrame(
            comparisons:
                snapshot != null && snapshot.range == ProgressRange.today
                ? snapshot.comparisons
                : const [],
            header: ProgressTabHeader(
              subtitle: name == null
                  ? 'A little perspective on your day.'
                  : 'A little perspective on your day, $name.',
              onProfileTap: () => _onNavSelected(4),
            ),
            body: (controller, pinnable) =>
                _buildBody(context, state, controller, pinnable),
            navigation: Positioned(
              left: AppResponsive.value(context, 14),
              right: AppResponsive.value(context, 14),
              bottom: AppFloatingNavigationBar.bottomOffset(context),
              child: AppFloatingNavigationBar(
                selectedIndex: 3,
                onSelected: _onNavSelected,
              ),
            ),
          );
        },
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
    final snapshot = state.snapshot;
    final showToday = snapshot != null && snapshot.range == ProgressRange.today;
    final failed = !showToday && state.status == ProgressStatus.failure;
    final today = DateTime.now();

    final Widget content;
    if (showToday) {
      content = _buildCards(context, snapshot, today, pinnable);
    } else if (failed) {
      content = _ProgressStatus(
        title: 'Couldn’t load your progress',
        actionLabel: 'Try again',
        onAction: () =>
            _bloc.add(const ProgressRangeChanged(ProgressRange.today)),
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
      // The header is fixed above the page (see ProgressScrollFrame).
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          v(20),
          AppOverlayScaffold.contentTop(context, ProgressTabHeader.cardTop),
          v(20),
          0,
        ),
        child: content,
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
    final comparisons = snapshot.comparisons;
    final todayDay = snapshot.weeklyDays.where((d) => d.isToday);
    final hasToday = todayDay.isNotEmpty && todayDay.first.hasData;
    final dateLabel =
        '${DateFormat('EEEE, MMM d').format(today)} · '
        '${hasToday ? 'From logged food' : 'No meals logged yet'}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pinnable(
          TodayNutritionCard(comparisons: comparisons, dateLabel: dateLabel),
        ),
        ...AppEntrance.list(startIndex: 1, [
          SizedBox(height: v(20)),
          WeeklyProgressCard(
            comparisons: List<NutrientComparison>.of(comparisons),
            days: snapshot.weeklyDays,
            today: today,
          ),
          SizedBox(height: v(20)),
          InsightsLinkRow(
            onTap: () => GoRouter.maybeOf(context)?.pushNamed('insights'),
          ),
        ]),
      ],
    );
  }
}

class _ProgressStatus extends StatelessWidget {
  const _ProgressStatus({
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Container(
      padding: EdgeInsets.all(v(20)),
      decoration: BoxDecoration(
        color: AppColors.surfaceGreen,
        borderRadius: BorderRadius.circular(v(30)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 16),
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: v(8)),
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.darkGreen,
              minimumSize: Size(0, v(44)),
            ),
            child: Text(
              actionLabel,
              style: TextStyle(
                fontSize: AppResponsive.font(context, 14),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
