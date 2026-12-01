import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_floating_navigation_bar.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../meals/presentation/widgets/meal_flow_header.dart';
import '../../domain/entities/profile_settings.dart';
import '../bloc/profile_bloc.dart';
import '../widgets/notifications_settings_widgets.dart';
import '../widgets/profile_widgets.dart';

/// Notifications Settings (Figma "Notifications Settings", 206:5840, route
/// `profile-notifications`). Edits a local draft of [ProfileSettings]; "Save
/// changes" stores it through [ProfileBloc] and returns after it is saved.
class NotificationsSettingsScreen extends StatefulWidget {
  const NotificationsSettingsScreen({super.key, this.saveTimeout});

  /// How long to wait for the save before reporting a failure.
  final Duration? saveTimeout;

  /// Header height below the status bar at the 390 reference width (the
  /// Figma header plus room for the two-line title).
  static const double headerHeight = 170;

  @override
  State<NotificationsSettingsScreen> createState() =>
      _NotificationsSettingsScreenState();
}

class _NotificationsSettingsScreenState
    extends State<NotificationsSettingsScreen> {
  static const _mealScheduleOptions = [
    'Daily check-in',
    '3x daily · Meals',
    'Lunch & Dinner',
  ];
  static const _waterScheduleOptions = [
    'Every 2 hours',
    '4x daily · Hydration',
    'Morning & evening',
  ];

  ProfileSettings _draft = const ProfileSettings();
  bool _syncedFromBloc = false;
  bool _hasUnsavedChanges = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bloc = _maybeBloc();
      if (bloc != null && bloc.state.status == ProfileStatus.initial) {
        bloc.add(const ProfileStarted());
      }
    });
  }

  ProfileBloc? _maybeBloc() {
    try {
      return BlocProvider.of<ProfileBloc>(context, listen: false);
    } on FlutterError {
      return null;
    }
  }

  void _edit(ProfileSettings next) => setState(() {
    _draft = next;
    _hasUnsavedChanges = true;
  });

  static String _formatTime(int hour, int minute) {
    final period = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;
    return '$displayHour:${minute.toString().padLeft(2, '0')} $period';
  }

  Future<void> _pickCustomMealTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: _draft.reminderHour,
        minute: _draft.reminderMinute,
      ),
    );
    if (picked == null || !mounted) return;
    _edit(
      _draft.copyWith(
        mealReminders: true,
        reminderHour: picked.hour,
        reminderMinute: picked.minute,
        mealScheduleLabel:
            'Daily at ${_formatTime(picked.hour, picked.minute)}',
      ),
    );
  }

  Future<void> _pickQuietHours() async {
    final result = await showQuietHoursPickerDialog(
      context,
      currentLabel: _draft.quietHoursLabel,
    );
    if (result == null || !mounted) return;
    _edit(
      result.cleared
          ? _draft.copyWith(clearQuietHours: true)
          : _draft.copyWith(quietHoursLabel: result.label),
    );
  }

  void _goBack() {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else {
      router?.goNamed('profile');
    }
  }

  /// Saves the draft and returns once [ProfileBloc] confirms; a failure or a
  /// timeout keeps the screen open with an error.
  Future<void> _save() async {
    final bloc = _maybeBloc();
    if (bloc == null) {
      AppToast.show(
        context,
        message: 'Your preferences can’t be saved right now.',
        type: AppToastType.warning,
      );
      return;
    }
    setState(() => _saving = true);
    final result = bloc.stream
        .firstWhere((s) => s.errorMessage != null || s.feedbackMessage != null)
        .timeout(widget.saveTimeout ?? const Duration(seconds: 10));
    bloc.add(ProfileSettingsUpdated(_draft));

    var saved = false;
    try {
      saved = (await result).errorMessage == null;
    } on TimeoutException {
      saved = false;
    } on StateError {
      saved = false;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    if (saved) {
      _hasUnsavedChanges = false;
      AppToast.show(
        context,
        message: 'Notification preferences saved.',
        type: AppToastType.success,
      );
      _goBack();
    } else {
      AppToast.show(
        context,
        message: 'Couldn’t save your preferences. Try again.',
        type: AppToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: BlocBuilder<ProfileBloc, ProfileState>(
        builder: (context, state) {
          // Start from the saved settings once, then keep the local draft.
          if (!_syncedFromBloc) {
            _draft = state.settings;
            _syncedFromBloc = state.status == ProfileStatus.loaded;
          }
          return AppOverlayScaffold(
            header: MealFlowHeader(
              title: 'Notifications settings.',
              subtitle: 'A routine that works for you.',
              backLabel: 'Profile & Settings',
              bodyHeight: NotificationsSettingsScreen.headerHeight,
              titleMaxLines: 2,
              onBack: _goBack,
            ),
            body: _buildBody(context),
            foregrounds: const [ProfileFloatingNavBar()],
          );
        },
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final mealSchedule = _draft.mealReminders
        ? (_draft.mealScheduleLabel ??
              'Daily at ${_formatTime(_draft.reminderHour, _draft.reminderMinute)}')
        : null;
    final waterSchedule = _draft.waterReminders
        ? (_draft.waterScheduleLabel ?? 'Every 2 hours')
        : null;

    final mealActions = <SettingsDropdownAction>[
      for (final option in _mealScheduleOptions)
        SettingsDropdownAction(
          label: option,
          isSelected:
              _draft.mealReminders && _draft.mealScheduleLabel == option,
          onSelected: () => _edit(
            _draft.copyWith(mealReminders: true, mealScheduleLabel: option),
          ),
        ),
      SettingsDropdownAction(
        label: 'Custom time…',
        onSelected: _pickCustomMealTime,
      ),
      if (_draft.mealReminders)
        SettingsDropdownAction(
          label: 'Turn off',
          onSelected: () => _edit(
            _draft.copyWith(mealReminders: false, clearMealSchedule: true),
          ),
        ),
    ];
    final waterActions = <SettingsDropdownAction>[
      for (final option in _waterScheduleOptions)
        SettingsDropdownAction(
          label: option,
          isSelected:
              _draft.waterReminders && _draft.waterScheduleLabel == option,
          onSelected: () => _edit(
            _draft.copyWith(waterReminders: true, waterScheduleLabel: option),
          ),
        ),
      if (_draft.waterReminders)
        SettingsDropdownAction(
          label: 'Turn off',
          onSelected: () => _edit(
            _draft.copyWith(waterReminders: false, clearWaterSchedule: true),
          ),
        ),
    ];
    final mutedStyle = TextStyle(
      color: AppColors.mutedGreen,
      fontSize: AppResponsive.font(context, 15),
      height: 1.4,
    );

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        v(20),
        AppOverlayScaffold.contentTop(
              context,
              NotificationsSettingsScreen.headerHeight,
            ) +
            v(16),
        v(20),
        AppFloatingNavigationBar.bottomOffset(context) + v(96),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DevicePermissionCard(
            permissionStatus: _draft.pushPermissionStatus,
            onStatusChanged: (status) =>
                _edit(_draft.copyWith(pushPermissionStatus: status)),
          ),
          SizedBox(height: v(16)),
          ReminderScheduleCard(
            icon: Icons.restaurant_rounded,
            title: 'Meal logging reminders',
            scheduleSubtitle: mealSchedule ?? 'No saved schedule',
            rowLabel: 'Meal reminders',
            selectedLabel: mealSchedule ?? 'Choose',
            actions: mealActions,
          ),
          SizedBox(height: v(16)),
          ReminderScheduleCard(
            icon: Icons.water_drop_outlined,
            title: 'Water reminders',
            scheduleSubtitle: waterSchedule ?? 'No saved schedule',
            rowLabel: 'Water reminders',
            selectedLabel: waterSchedule ?? 'Choose',
            actions: waterActions,
          ),
          SizedBox(height: v(16)),
          SoundAndQuietHoursCard(
            selectedSound: _draft.reminderSound,
            onSoundChanged: (sound) => _edit(
              sound == null
                  ? _draft.copyWith(clearReminderSound: true)
                  : _draft.copyWith(reminderSound: sound),
            ),
            quietHoursLabel: _draft.quietHoursLabel,
            onPickQuietHours: _pickQuietHours,
            weeklyInsights: _draft.weeklyInsights,
            onWeeklyInsightsChanged: (value) =>
                _edit(_draft.copyWith(weeklyInsights: value)),
          ),
          SizedBox(height: v(22)),
          Text(
            'Schedules and preferences are editable drafts, not active '
            'reminders.',
            style: mutedStyle,
          ),
          SizedBox(height: v(22)),
          SizedBox(
            height: v(54),
            child: FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.green,
                foregroundColor: Colors.white,
                disabledBackgroundColor: AppColors.green.withValues(alpha: .6),
                disabledForegroundColor: Colors.white,
                shape: const StadiumBorder(),
              ),
              child: Text(
                _saving ? 'Saving…' : 'Save changes',
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 16),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          SizedBox(height: v(14)),
          Semantics(
            liveRegion: true,
            child: Text(
              _hasUnsavedChanges
                  ? 'Draft only · Unsaved changes'
                  : 'Draft only · No changes yet',
              textAlign: TextAlign.center,
              style: mutedStyle.copyWith(
                fontSize: AppResponsive.font(context, 14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
