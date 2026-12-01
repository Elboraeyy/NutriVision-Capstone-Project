import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';

// Notifications Settings sections, matching the Figma "Notifications
// Settings" frame (206:5840) at the 390 reference width. See
// docs/figma/profile/notifications-settings/design-notes.md.

TextStyle _cardTitleStyle(BuildContext context) => TextStyle(
  color: AppColors.darkGreen,
  fontSize: AppResponsive.font(context, 18),
  fontWeight: FontWeight.w800,
);

TextStyle _rowLabelStyle(BuildContext context) => TextStyle(
  color: AppColors.darkGreen,
  fontSize: AppResponsive.font(context, 15),
  fontWeight: FontWeight.w700,
);

TextStyle _bodyStyle(BuildContext context) => TextStyle(
  color: AppColors.mutedGreen,
  fontSize: AppResponsive.font(context, 14),
  height: 1.4,
);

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

/// Outline pill ("Choose ⌄") that opens a menu of [actions].
class SettingsActionDropdown extends StatelessWidget {
  const SettingsActionDropdown({
    super.key,
    required this.label,
    required this.actions,
    required this.semanticsLabel,
  });

  final String label;
  final List<SettingsDropdownAction> actions;

  /// The setting the pill controls, e.g. "Meal reminders".
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$semanticsLabel, $label',
      hint: 'Double tap to change',
      excludeSemantics: true,
      child: PopupMenuButton<int>(
        tooltip: semanticsLabel,
        color: AppColors.cream,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppResponsive.value(context, 18)),
          side: const BorderSide(color: AppColors.borderGreen),
        ),
        onSelected: (index) => actions[index].onSelected(),
        itemBuilder: (_) => [
          for (var i = 0; i < actions.length; i++)
            PopupMenuItem<int>(
              value: i,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      actions[i].label,
                      style: TextStyle(
                        color: AppColors.darkGreen,
                        fontSize: AppResponsive.font(context, 15),
                        fontWeight: actions[i].isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (actions[i].isSelected) ...[
                    SizedBox(width: AppResponsive.value(context, 8)),
                    Icon(
                      Icons.check_rounded,
                      color: AppColors.green,
                      size: AppResponsive.value(context, 18),
                    ),
                  ],
                ],
              ),
            ),
        ],
        child: _PillSurface(label: label),
      ),
    );
  }
}

/// Outline pill that runs [onTap] (e.g. the quiet hours picker).
class SettingsPickerPill extends StatelessWidget {
  const SettingsPickerPill({
    super.key,
    required this.label,
    required this.onTap,
    required this.semanticsLabel,
  });

  final String label;
  final VoidCallback onTap;
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$semanticsLabel, $label',
      hint: 'Double tap to change',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: _PillSurface(label: label),
        ),
      ),
    );
  }
}

class _PillSurface extends StatelessWidget {
  const _PillSurface({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Container(
      constraints: BoxConstraints(
        minHeight: v(44),
        minWidth: v(88),
        maxWidth: v(200),
      ),
      padding: EdgeInsets.fromLTRB(v(18), v(6), v(14), v(6)),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(v(30)),
        border: Border.all(color: AppColors.borderGreen),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 14),
              ),
            ),
          ),
          SizedBox(width: v(10)),
          Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AppColors.darkGreen,
            size: v(20),
          ),
        ],
      ),
    );
  }
}

/// A label on the left and a pill on the right.
class _SettingRow extends StatelessWidget {
  const _SettingRow({required this.label, required this.pill});

  final String label;
  final Widget pill;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label, style: _rowLabelStyle(context))),
        SizedBox(width: AppResponsive.value(context, 12)),
        pill,
      ],
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.color, required this.children});

  final Color color;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(v(18), v(20), v(18), v(20)),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(v(30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

/// "Device permission" card: the in-app push preference.
class DevicePermissionCard extends StatelessWidget {
  const DevicePermissionCard({
    super.key,
    required this.permissionStatus,
    required this.onStatusChanged,
  });

  /// `notChecked`, `granted` or `denied`.
  final String permissionStatus;
  final ValueChanged<String> onStatusChanged;

  @override
  Widget build(BuildContext context) {
    final description = switch (permissionStatus) {
      'granted' =>
        'You chose to allow reminders. You may still need to allow '
            'notifications in your device settings.',
      'denied' =>
        'Reminders are paused. Allow them here whenever you’re ready.',
      _ =>
        'Permission hasn’t been checked. You may need to allow '
            'notifications in your device settings.',
    };
    final pillLabel = switch (permissionStatus) {
      'granted' => 'Allowed',
      'denied' => 'Paused',
      _ => 'Choose',
    };
    return _SettingsCard(
      color: AppColors.surfaceGreen,
      children: [
        Semantics(
          header: true,
          child: Text('Device permission', style: _cardTitleStyle(context)),
        ),
        SizedBox(height: AppResponsive.value(context, 12)),
        Text(description, style: _bodyStyle(context)),
        SizedBox(height: AppResponsive.value(context, 16)),
        _SettingRow(
          label: 'Push notifications',
          pill: SettingsActionDropdown(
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
        ),
      ],
    );
  }
}

/// Soft green meal or water reminder card: icon, title, saved schedule and
/// the schedule pill.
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
    double v(double base) => AppResponsive.value(context, base);
    return _SettingsCard(
      color: AppColors.softGreen,
      children: [
        Row(
          children: [
            SizedBox(
              width: v(48),
              child: Icon(icon, color: AppColors.darkGreen, size: v(26)),
            ),
            SizedBox(width: v(12)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: TextStyle(
                        color: AppColors.darkGreen,
                        fontSize: AppResponsive.font(context, 15),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  SizedBox(height: v(6)),
                  Text(
                    scheduleSubtitle,
                    style: TextStyle(
                      color: AppColors.mutedGreen,
                      fontSize: AppResponsive.font(context, 13),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: v(22)),
        _SettingRow(
          label: rowLabel,
          pill: SettingsActionDropdown(
            label: selectedLabel,
            actions: actions,
            semanticsLabel: rowLabel,
          ),
        ),
      ],
    );
  }
}

/// "Sound & quiet hours" card: reminder sound, quiet hours and the weekly
/// insights switch.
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
    double v(double base) => AppResponsive.value(context, base);
    final divider = Padding(
      padding: EdgeInsets.symmetric(vertical: v(16)),
      child: const Divider(
        height: 1,
        thickness: 1,
        color: AppColors.borderGreen,
      ),
    );
    return _SettingsCard(
      color: AppColors.surfaceGreen,
      children: [
        Semantics(
          header: true,
          child: Text('Sound & quiet hours', style: _cardTitleStyle(context)),
        ),
        SizedBox(height: v(16)),
        _SettingRow(
          label: 'Reminder sound',
          pill: SettingsActionDropdown(
            label: selectedSound ?? 'Choose',
            semanticsLabel: 'Reminder sound',
            actions: [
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
            ],
          ),
        ),
        divider,
        _SettingRow(
          label: 'Quiet hours',
          pill: SettingsPickerPill(
            label: quietHoursLabel ?? 'Not set',
            onTap: onPickQuietHours,
            semanticsLabel: 'Quiet hours',
          ),
        ),
        divider,
        MergeSemantics(
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Weekly insights summary',
                  style: _rowLabelStyle(context),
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
        ),
        SizedBox(height: v(14)),
        Text(
          'Choose a sound preference and a time range for quieter reminders.',
          style: _bodyStyle(context),
        ),
      ],
    );
  }
}

/// Dialog for choosing or clearing the quiet hours window.
Future<({bool cleared, String? label})?> showQuietHoursPickerDialog(
  BuildContext context, {
  String? currentLabel,
}) {
  return showDialog<({bool cleared, String? label})>(
    context: context,
    builder: (dialogCtx) => AlertDialog(
      backgroundColor: AppColors.cream,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppResponsive.value(dialogCtx, 24)),
      ),
      title: Text(
        'Quiet hours',
        style: TextStyle(
          color: AppColors.darkGreen,
          fontSize: AppResponsive.font(dialogCtx, 18),
          fontWeight: FontWeight.w800,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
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
                        ? FontWeight.w700
                        : FontWeight.w500,
                    fontSize: AppResponsive.font(dialogCtx, 15),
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
            style: TextStyle(color: AppColors.darkGreen),
          ),
        ),
      ],
    ),
  );
}
