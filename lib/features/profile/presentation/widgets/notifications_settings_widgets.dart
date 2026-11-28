import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';

/// Green rounded header with a back link to Profile & Settings (Figma 185:5076).
class NotificationsSettingsHeader extends StatelessWidget {
  const NotificationsSettingsHeader({super.key, required this.onBack});

  static const double baseHeight = 128;
  static const double overlapDepth = 36;

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;

    return Container(
      height: topInset + AppResponsive.value(context, baseHeight),
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        AppResponsive.value(context, 16),
        topInset + AppResponsive.value(context, 4),
        AppResponsive.value(context, 22),
        AppResponsive.value(context, 10),
      ),
      decoration: BoxDecoration(
        color: AppColors.green,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(AppResponsive.value(context, 38)),
          bottomRight: Radius.circular(AppResponsive.value(context, 38)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onBack,
              borderRadius: BorderRadius.circular(24),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: AppResponsive.value(context, 6),
                  vertical: AppResponsive.value(context, 4),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                      size: AppResponsive.value(context, 18),
                    ),
                    SizedBox(width: AppResponsive.value(context, 6)),
                    Text(
                      'Profile & Settings',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: AppResponsive.font(context, 12.5),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 4)),
          Align(
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  'Notifications\nsettings.',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: AppResponsive.font(context, 24),
                    fontWeight: FontWeight.w800,
                    height: 1.05,
                  ),
                ),
                SizedBox(height: AppResponsive.value(context, 4)),
                Text(
                  'A routine that works for you.',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.softGreen,
                    fontSize: AppResponsive.font(context, 11.5),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Menu choice rendered inside [SettingsActionDropdown].
class SettingsDropdownAction {
  const SettingsDropdownAction({
    required this.label,
    required this.onSelected,
    this.isSelected = false,
  });

  final String label;
  final VoidCallback onSelected;
  final bool isSelected;
}

/// Rounded bordered pill button displaying a dropdown menu of actions.
class SettingsActionDropdown extends StatelessWidget {
  const SettingsActionDropdown({
    super.key,
    required this.label,
    required this.actions,
    this.semanticsLabel,
  });

  final String label;
  final List<SettingsDropdownAction> actions;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticsLabel ?? label,
      child: PopupMenuButton<int>(
        tooltip: semanticsLabel ?? label,
        color: AppColors.cream,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.borderGreen),
        ),
        onSelected: (index) => actions[index].onSelected(),
        itemBuilder: (_) => [
          for (var i = 0; i < actions.length; i++)
            PopupMenuItem<int>(
              value: i,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Expanded(
                    child: Text(
                      actions[i].label,
                      style: TextStyle(
                        color: AppColors.darkGreen,
                        fontSize: AppResponsive.font(context, 13),
                        fontWeight: actions[i].isSelected
                            ? FontWeight.w800
                            : FontWeight.w600,
                      ),
                    ),
                  ),
                  if (actions[i].isSelected) ...[
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.check_rounded,
                      color: AppColors.green,
                      size: 16,
                    ),
                  ],
                ],
              ),
            ),
        ],
        child: _DropdownPillSurface(label: label),
      ),
    );
  }
}

/// Rounded bordered pill button used for direct custom pickers (e.g. quiet hours).
class SettingsPickerPill extends StatelessWidget {
  const SettingsPickerPill({
    super.key,
    required this.label,
    required this.onTap,
    this.semanticsLabel,
  });

  final String label;
  final VoidCallback onTap;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticsLabel ?? label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(100),
          child: _DropdownPillSurface(label: label),
        ),
      ),
    );
  }
}

class _DropdownPillSurface extends StatelessWidget {
  const _DropdownPillSurface({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        minWidth: AppResponsive.value(context, 94),
        maxWidth: AppResponsive.value(context, 170),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: AppResponsive.value(context, 12),
        vertical: AppResponsive.value(context, 7),
      ),
      decoration: BoxDecoration(
        color: AppColors.cream.withValues(alpha: .72),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: AppColors.borderGreen),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 12),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SizedBox(width: AppResponsive.value(context, 6)),
          Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AppColors.darkGreen,
            size: AppResponsive.value(context, 16),
          ),
        ],
      ),
    );
  }
}

Color _settingsCardSurface({bool solid = false}) => solid
    ? AppColors.softGreen
    : Color.alphaBlend(
        AppColors.softGreen.withValues(alpha: .65),
        Colors.white,
      );

/// Device notification permission card overlapping the header.
class DevicePermissionCard extends StatelessWidget {
  const DevicePermissionCard({
    super.key,
    required this.permissionStatus,
    required this.onStatusChanged,
  });

  final String permissionStatus;
  final ValueChanged<String> onStatusChanged;

  @override
  Widget build(BuildContext context) {
    final description = switch (permissionStatus) {
      'granted' =>
        'Notifications are allowed on this device. Adjust meal, hydration & weekly insight schedules below.',
      'denied' =>
        'Notifications are paused on this device. Allow them below whenever you are ready.',
      _ =>
        "Permission hasn't been enabled yet. Choose whether to allow NutriVision reminders on this device.",
    };

    final pillLabel = switch (permissionStatus) {
      'granted' => 'Allowed',
      'denied' => 'Paused',
      _ => 'Choose',
    };

    return Container(
      padding: EdgeInsets.all(AppResponsive.value(context, 18)),
      decoration: BoxDecoration(
        color: _settingsCardSurface(solid: true),
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Device permission',
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 15),
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 8)),
          Text(
            description,
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 12),
              height: 1.35,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 16)),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Push notifications',
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 13),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 10)),
              SettingsActionDropdown(
                label: pillLabel,
                semanticsLabel: 'Push notifications',
                actions: [
                  SettingsDropdownAction(
                    label: 'Allow notifications',
                    isSelected: permissionStatus == 'granted',
                    onSelected: () => onStatusChanged('granted'),
                  ),
                  SettingsDropdownAction(
                    label: 'Pause notifications',
                    isSelected: permissionStatus == 'denied',
                    onSelected: () => onStatusChanged('denied'),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Card for meal or water reminder schedule configuration matching Figma.
class ReminderScheduleCard extends StatelessWidget {
  const ReminderScheduleCard({
    super.key,
    required this.icon,
    required this.title,
    required this.scheduleSubtitle,
    required this.rowLabel,
    required this.selectedLabel,
    required this.actions,
  });

  final IconData icon;
  final String title;
  final String scheduleSubtitle;
  final String rowLabel;
  final String selectedLabel;
  final List<SettingsDropdownAction> actions;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(AppResponsive.value(context, 18)),
      decoration: BoxDecoration(
        color: _settingsCardSurface(),
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: AppResponsive.value(context, 38),
                height: AppResponsive.value(context, 38),
                decoration: BoxDecoration(
                  color: AppColors.borderGreen.withValues(alpha: .32),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: AppColors.darkGreen,
                  size: AppResponsive.value(context, 18),
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 12)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: AppColors.darkGreen,
                        fontSize: AppResponsive.font(context, 15),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: AppResponsive.value(context, 2)),
                    Text(
                      scheduleSubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.mutedGreen,
                        fontSize: AppResponsive.font(context, 11.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 16)),
          Row(
            children: [
              Expanded(
                child: Text(
                  rowLabel,
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 13),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 10)),
              SettingsActionDropdown(
                label: selectedLabel,
                actions: actions,
                semanticsLabel: rowLabel,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Sound preference, weekly insights, and quiet-hours card.
class SoundAndQuietHoursCard extends StatelessWidget {
  const SoundAndQuietHoursCard({
    super.key,
    required this.selectedSound,
    required this.onSoundChanged,
    required this.quietHoursLabel,
    required this.onPickQuietHours,
    required this.weeklyInsights,
    required this.onWeeklyInsightsChanged,
  });

  final String? selectedSound;
  final ValueChanged<String?> onSoundChanged;
  final String? quietHoursLabel;
  final VoidCallback onPickQuietHours;
  final bool weeklyInsights;
  final ValueChanged<bool> onWeeklyInsightsChanged;

  static const _soundOptions = ['Default chime', 'Gentle bell', 'Silent'];

  @override
  Widget build(BuildContext context) {
    final soundActions = <SettingsDropdownAction>[
      for (final sound in _soundOptions)
        SettingsDropdownAction(
          label: sound,
          isSelected: selectedSound == sound,
          onSelected: () => onSoundChanged(sound),
        ),
      if (selectedSound != null)
        SettingsDropdownAction(
          label: 'Reset to default',
          onSelected: () => onSoundChanged(null),
        ),
    ];

    return Container(
      padding: EdgeInsets.all(AppResponsive.value(context, 18)),
      decoration: BoxDecoration(
        color: _settingsCardSurface(),
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sound & quiet hours',
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 15),
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 14)),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Reminder sound',
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 13),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 10)),
              SettingsActionDropdown(
                label: selectedSound ?? 'Choose',
                actions: soundActions,
                semanticsLabel: 'Reminder sound',
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              vertical: AppResponsive.value(context, 14),
            ),
            child: Divider(
              height: 1,
              thickness: 1,
              color: AppColors.borderGreen.withValues(alpha: .55),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Quiet hours',
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 13),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 10)),
              SettingsPickerPill(
                label: quietHoursLabel ?? 'Not set',
                onTap: onPickQuietHours,
                semanticsLabel: 'Quiet hours',
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              vertical: AppResponsive.value(context, 14),
            ),
            child: Divider(
              height: 1,
              thickness: 1,
              color: AppColors.borderGreen.withValues(alpha: .55),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Weekly insights summary',
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: AppResponsive.font(context, 13),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Switch(
                value: weeklyInsights,
                onChanged: onWeeklyInsightsChanged,
                activeThumbColor: Colors.white,
                activeTrackColor: AppColors.green,
                inactiveThumbColor: Colors.white,
                inactiveTrackColor: AppColors.borderGreen,
                trackOutlineColor: const WidgetStatePropertyAll(
                  Colors.transparent,
                ),
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 8)),
          Text(
            'Choose a sound preference and a time range for quieter reminders.',
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 11.5),
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

/// Dialog for choosing or clearing quiet hours window.
Future<({bool cleared, String? label})?> showQuietHoursPickerDialog(
  BuildContext context, {
  String? currentLabel,
}) {
  return showDialog<({bool cleared, String? label})>(
    context: context,
    builder: (dialogCtx) => AlertDialog(
      backgroundColor: AppColors.cream,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(
        'Quiet hours',
        style: TextStyle(
          color: AppColors.darkGreen,
          fontSize: AppResponsive.font(context, 17),
          fontWeight: FontWeight.w800,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final range in const [
            '10:00 PM - 7:00 AM',
            '11:00 PM - 8:00 AM',
            '9:30 PM - 6:30 AM',
          ])
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                range,
                style: TextStyle(
                  color: AppColors.darkGreen,
                  fontWeight: currentLabel == range
                      ? FontWeight.w800
                      : FontWeight.w600,
                  fontSize: AppResponsive.font(context, 14),
                ),
              ),
              trailing: currentLabel == range
                  ? const Icon(
                      Icons.check_circle_rounded,
                      color: AppColors.green,
                    )
                  : null,
              onTap: () =>
                  Navigator.of(dialogCtx).pop((cleared: false, label: range)),
            ),
        ],
      ),
      actions: [
        if (currentLabel != null)
          TextButton(
            onPressed: () =>
                Navigator.of(dialogCtx).pop((cleared: true, label: null)),
            child: const Text(
              'Clear',
              style: TextStyle(color: AppColors.errorRed),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.of(dialogCtx).pop(),
          child: const Text(
            'Cancel',
            style: TextStyle(color: AppColors.mutedGreen),
          ),
        ),
      ],
    ),
  );
}
