import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../domain/entities/profile_settings.dart';
import '../bloc/profile_bloc.dart';
import '../widgets/notifications_settings_widgets.dart';
import '../widgets/profile_widgets.dart';

/// Notifications Settings screen matching Figma node 185:5076.
class NotificationsSettingsScreen extends StatefulWidget {
  const NotificationsSettingsScreen({super.key});

  @override
  State<NotificationsSettingsScreen> createState() =>
      _NotificationsSettingsScreenState();
}

class _NotificationsSettingsScreenState
    extends State<NotificationsSettingsScreen> {
  late ProfileSettings _draft;
  bool _syncedFromBloc = false;
  bool _hasUnsavedChanges = false;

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

  @override
  void initState() {
    super.initState();
    _draft = const ProfileSettings();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bloc = _maybeProfileBloc(context);
      if (bloc != null && bloc.state.status == ProfileStatus.initial) {
        bloc.add(const ProfileStarted());
      }
    });
  }

  ProfileBloc? _maybeProfileBloc(BuildContext context) {
    try {
      return BlocProvider.of<ProfileBloc>(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  String _formatTime(int hour, int minute) {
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
    final formatted = _formatTime(picked.hour, picked.minute);
    setState(() {
      _draft = _draft.copyWith(
        mealReminders: true,
        reminderHour: picked.hour,
        reminderMinute: picked.minute,
        mealScheduleLabel: 'Daily at $formatted',
      );
      _hasUnsavedChanges = true;
    });
  }

  Future<void> _pickQuietHours() async {
    final result = await showQuietHoursPickerDialog(
      context,
      currentLabel: _draft.quietHoursLabel,
    );
    if (result == null || !mounted) return;
    setState(() {
      _draft = result.cleared
          ? _draft.copyWith(clearQuietHours: true)
          : _draft.copyWith(quietHoursLabel: result.label);
      _hasUnsavedChanges = true;
    });
  }

  void _saveChanges() {
    try {
      context.read<ProfileBloc>().add(ProfileSettingsUpdated(_draft));
    } catch (_) {}
    AppToast.show(
      context,
      message: 'Notification preferences saved.',
      type: AppToastType.success,
    );
    if (context.canPop()) {
      context.pop();
    } else {
      context.goNamed('profile');
    }
  }

  @override
  Widget build(BuildContext context) {
    final headerHeight = AppOverlayScaffold.contentTop(
      context,
      NotificationsSettingsHeader.baseHeight,
    );
    final overlap = AppResponsive.value(
      context,
      NotificationsSettingsHeader.overlapDepth,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: BlocBuilder<ProfileBloc, ProfileState>(
        builder: (context, state) {
          if (!_syncedFromBloc && state.status == ProfileStatus.loaded) {
            _draft = state.settings;
            _syncedFromBloc = true;
          } else if (!_syncedFromBloc) {
            _draft = state.settings;
          }

          final mealActiveText = _draft.mealReminders
              ? (_draft.mealScheduleLabel ??
                    'Daily at ${_formatTime(_draft.reminderHour, _draft.reminderMinute)}')
              : 'No saved schedule';
          final mealPillLabel = _draft.mealReminders
              ? (_draft.mealScheduleLabel ??
                    _formatTime(_draft.reminderHour, _draft.reminderMinute))
              : 'Choose';

          final waterActiveText = _draft.waterReminders
              ? (_draft.waterScheduleLabel ?? 'Every 2 hours')
              : 'No saved schedule';
          final waterPillLabel = _draft.waterReminders
              ? (_draft.waterScheduleLabel ?? 'Every 2 hours')
              : 'Choose';

          final mealActions = <SettingsDropdownAction>[
            for (final option in _mealScheduleOptions)
              SettingsDropdownAction(
                label: option,
                isSelected:
                    _draft.mealReminders && _draft.mealScheduleLabel == option,
                onSelected: () {
                  setState(() {
                    _draft = _draft.copyWith(
                      mealReminders: true,
                      mealScheduleLabel: option,
                    );
                    _hasUnsavedChanges = true;
                  });
                },
              ),
            SettingsDropdownAction(
              label: 'Custom time...',
              onSelected: _pickCustomMealTime,
            ),
            if (_draft.mealReminders)
              SettingsDropdownAction(
                label: 'Turn off',
                onSelected: () {
                  setState(() {
                    _draft = _draft.copyWith(
                      mealReminders: false,
                      clearMealSchedule: true,
                    );
                    _hasUnsavedChanges = true;
                  });
                },
              ),
          ];

          final waterActions = <SettingsDropdownAction>[
            for (final option in _waterScheduleOptions)
              SettingsDropdownAction(
                label: option,
                isSelected:
                    _draft.waterReminders &&
                    _draft.waterScheduleLabel == option,
                onSelected: () {
                  setState(() {
                    _draft = _draft.copyWith(
                      waterReminders: true,
                      waterScheduleLabel: option,
                    );
                    _hasUnsavedChanges = true;
                  });
                },
              ),
            if (_draft.waterReminders)
              SettingsDropdownAction(
                label: 'Turn off',
                onSelected: () {
                  setState(() {
                    _draft = _draft.copyWith(
                      waterReminders: false,
                      clearWaterSchedule: true,
                    );
                    _hasUnsavedChanges = true;
                  });
                },
              ),
          ];

          return AppOverlayScaffold(
            header: NotificationsSettingsHeader(
              onBack: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.goNamed('profile');
                }
              },
            ),
            foregrounds: const [ProfileFloatingNavBar()],
            body: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                0,
                headerHeight - overlap,
                0,
                AppResponsive.value(context, 115),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Stack(
                    children: [
                      Container(
                        height: overlap * 2,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: AppColors.green,
                          borderRadius: BorderRadius.only(
                            bottomLeft: Radius.circular(
                              AppResponsive.value(context, 38),
                            ),
                            bottomRight: Radius.circular(
                              AppResponsive.value(context, 38),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          AppResponsive.value(context, 20),
                          overlap,
                          AppResponsive.value(context, 20),
                          0,
                        ),
                        child: DevicePermissionCard(
                          permissionStatus: _draft.pushPermissionStatus,
                          onStatusChanged: (status) {
                            setState(() {
                              _draft = _draft.copyWith(
                                pushPermissionStatus: status,
                              );
                              _hasUnsavedChanges = true;
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppResponsive.value(context, 20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(height: AppResponsive.value(context, 16)),
                        ReminderScheduleCard(
                          icon: Icons.restaurant_rounded,
                          title: 'Meal logging reminders',
                          scheduleSubtitle: mealActiveText,
                          rowLabel: 'Meal reminders',
                          selectedLabel: mealPillLabel,
                          actions: mealActions,
                        ),
                        SizedBox(height: AppResponsive.value(context, 16)),
                        ReminderScheduleCard(
                          icon: Icons.water_drop_outlined,
                          title: 'Water reminders',
                          scheduleSubtitle: waterActiveText,
                          rowLabel: 'Water reminders',
                          selectedLabel: waterPillLabel,
                          actions: waterActions,
                        ),
                        SizedBox(height: AppResponsive.value(context, 16)),
                        SoundAndQuietHoursCard(
                          selectedSound: _draft.reminderSound,
                          onSoundChanged: (sound) {
                            setState(() {
                              _draft = sound == null
                                  ? _draft.copyWith(clearReminderSound: true)
                                  : _draft.copyWith(reminderSound: sound);
                              _hasUnsavedChanges = true;
                            });
                          },
                          quietHoursLabel: _draft.quietHoursLabel,
                          onPickQuietHours: _pickQuietHours,
                          weeklyInsights: _draft.weeklyInsights,
                          onWeeklyInsightsChanged: (v) {
                            setState(() {
                              _draft = _draft.copyWith(weeklyInsights: v);
                              _hasUnsavedChanges = true;
                            });
                          },
                        ),
                        SizedBox(height: AppResponsive.value(context, 14)),
                        Text(
                          'Schedules and preferences are saved locally on your device once you tap Save changes.',
                          style: TextStyle(
                            color: AppColors.mutedGreen,
                            fontSize: AppResponsive.font(context, 11),
                            height: 1.35,
                          ),
                        ),
                        SizedBox(height: AppResponsive.value(context, 14)),
                        SizedBox(
                          height: AppResponsive.value(context, 52),
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _saveChanges,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.green,
                              foregroundColor: Colors.white,
                              shape: const StadiumBorder(),
                            ),
                            child: Text(
                              'Save changes',
                              style: TextStyle(
                                fontSize: AppResponsive.font(context, 15),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: AppResponsive.value(context, 8)),
                        Text(
                          _hasUnsavedChanges
                              ? 'Draft only · Unsaved changes ready'
                              : 'Saved preferences active',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.mutedGreen,
                            fontSize: AppResponsive.font(context, 11),
                          ),
                        ),
                      ],
                    ),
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
