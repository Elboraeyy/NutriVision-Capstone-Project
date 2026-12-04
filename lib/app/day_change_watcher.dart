import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/utils/calendar_days.dart';

/// Calls [onDayChanged] when the calendar day changes: when the app returns
/// to the foreground on another day, and at midnight while it stays open.
///
/// "Today" screens (Home totals, water) load once and then follow data
/// changes, so without this they kept showing yesterday after midnight
/// (audit, 2026-12-03). Placed in `MaterialApp.router`'s `builder`.
class DayChangeWatcher extends StatefulWidget {
  const DayChangeWatcher({
    super.key,
    required this.onDayChanged,
    required this.child,
    this.clock = DateTime.now,
  });

  final VoidCallback onDayChanged;
  final Widget child;

  /// The current time; replaced in tests.
  final DateTime Function() clock;

  @override
  State<DayChangeWatcher> createState() => _DayChangeWatcherState();
}

class _DayChangeWatcherState extends State<DayChangeWatcher>
    with WidgetsBindingObserver {
  late DateTime _day;
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    _day = CalendarDays.dateOnly(widget.clock());
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnight();
  }

  @override
  void dispose() {
    _midnight?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _check();
      // Timers may not fire while the app is in the background.
      _scheduleMidnight();
    }
  }

  void _scheduleMidnight() {
    _midnight?.cancel();
    final now = widget.clock();
    final next = CalendarDays.add(now, 1);
    // A second past midnight, so the new day has surely begun.
    final wait = next.difference(now) + const Duration(seconds: 1);
    _midnight = Timer(wait, () {
      _check();
      _scheduleMidnight();
    });
  }

  void _check() {
    if (!mounted) return;
    final today = CalendarDays.dateOnly(widget.clock());
    if (today == _day) return;
    _day = today;
    widget.onDayChanged();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
