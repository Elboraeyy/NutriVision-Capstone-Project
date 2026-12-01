import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';

// Privacy & Data Management sections, matching the Figma "Privacy & Data
// Management" frame (206:5750) at the 390 reference width. See
// docs/figma/profile/privacy-data-management/design-notes.md. The header is
// the shared MealFlowHeader.

TextStyle _cardTitleStyle(BuildContext context) => TextStyle(
  color: AppColors.darkGreen,
  fontSize: AppResponsive.font(context, 18),
  fontWeight: FontWeight.w800,
);

TextStyle _rowTitleStyle(BuildContext context, {Color? color}) => TextStyle(
  color: color ?? AppColors.darkGreen,
  fontSize: AppResponsive.font(context, 14),
  fontWeight: FontWeight.w700,
);

TextStyle _bodyStyle(BuildContext context, {Color? color}) => TextStyle(
  color: color ?? AppColors.mutedGreen,
  fontSize: AppResponsive.font(context, 12),
  height: 1.45,
);

Widget _divider(BuildContext context) => Padding(
  padding: EdgeInsets.symmetric(vertical: AppResponsive.value(context, 14)),
  child: const Divider(height: 1, thickness: 1, color: AppColors.borderGreen),
);

/// Rounded section card (surface green unless [backgroundColor] is set).
class PrivacySectionCard extends StatelessWidget {
  const PrivacySectionCard({
    super.key,
    required this.child,
    this.backgroundColor,
  });

  final Widget child;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(v(18), v(18), v(18), v(20)),
      decoration: BoxDecoration(
        color: backgroundColor ?? AppColors.surfaceGreen,
        borderRadius: BorderRadius.circular(v(30)),
      ),
      child: child,
    );
  }
}

/// A tappable row: title, subtitle and a chevron, with an optional leading
/// icon circle.
class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.icon,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Semantics(
      button: true,
      label: '$title. $subtitle',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(v(20)),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: v(52)),
          child: Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: v(44),
                  height: v(44),
                  decoration: const BoxDecoration(
                    color: AppColors.softGreen,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: AppColors.darkGreen, size: v(22)),
                ),
                SizedBox(width: v(14)),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: _rowTitleStyle(context)),
                    SizedBox(height: v(4)),
                    Text(subtitle, style: _bodyStyle(context)),
                  ],
                ),
              ),
              SizedBox(width: v(8)),
              Icon(
                Icons.chevron_right_rounded,
                color: AppColors.darkGreen,
                size: v(24),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "View your data": opens the food diary.
class ViewYourDataCard extends StatelessWidget {
  const ViewYourDataCard({
    super.key,
    required this.onOpenFoodDiary,
    this.summarySubtitle = 'View & review your logged food entries',
  });

  final String summarySubtitle;
  final VoidCallback onOpenFoodDiary;

  @override
  Widget build(BuildContext context) {
    return PrivacySectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text('View your data', style: _cardTitleStyle(context)),
          ),
          SizedBox(height: AppResponsive.value(context, 14)),
          _LinkRow(
            icon: Icons.edit_note_rounded,
            title: 'Open food diary',
            subtitle: summarySubtitle,
            onTap: onOpenFoodDiary,
          ),
        ],
      ),
    );
  }
}

/// A switch row whose title and subtitle are announced with the switch.
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    // The whole row toggles the switch.
    return MergeSemantics(
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(v(16)),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: _rowTitleStyle(context)),
                  SizedBox(height: v(4)),
                  Text(subtitle, style: _bodyStyle(context)),
                ],
              ),
            ),
            SizedBox(width: v(12)),
            Switch(
              value: value,
              onChanged: onChanged,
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
    );
  }
}

/// A heading with explanatory text below it.
class _InfoBlock extends StatelessWidget {
  const _InfoBlock({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: _rowTitleStyle(context)),
        SizedBox(height: AppResponsive.value(context, 10)),
        Text(body, style: _bodyStyle(context)),
      ],
    );
  }
}

/// Soft green "Privacy & AI data" card: the AI context and diagnostics
/// switches, how photos are used and the AI estimate reminder.
class PrivacyAndAiDataCard extends StatelessWidget {
  const PrivacyAndAiDataCard({
    super.key,
    required this.allowAiContext,
    required this.shareAnonymousAnalytics,
    required this.onToggleAiContext,
    required this.onToggleDiagnostics,
  });

  final bool allowAiContext;
  final bool shareAnonymousAnalytics;
  final ValueChanged<bool> onToggleAiContext;
  final ValueChanged<bool> onToggleDiagnostics;

  @override
  Widget build(BuildContext context) {
    return PrivacySectionCard(
      backgroundColor: AppColors.softGreen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text('Privacy & AI data', style: _cardTitleStyle(context)),
          ),
          SizedBox(height: AppResponsive.value(context, 14)),
          _SwitchRow(
            title: 'Use goals & intake in AI assistant',
            subtitle:
                'Lets meal scans and AI suggestions use your daily targets '
                'and allergies.',
            value: allowAiContext,
            onChanged: onToggleAiContext,
          ),
          _divider(context),
          _SwitchRow(
            title: 'Share anonymous usage diagnostics',
            subtitle: 'Helps improve food recognition and scanner reliability.',
            value: shareAnonymousAnalytics,
            onChanged: onToggleDiagnostics,
          ),
          _divider(context),
          const _InfoBlock(
            title: 'How photos are used',
            body:
                'AI estimates may be inaccurate. Review foods, portions and '
                'ingredients. Retention and training use must be explained by '
                'the service before consent.',
          ),
          _divider(context),
          const _InfoBlock(
            title: 'Review AI estimates',
            body:
                'Meal recognition can be inaccurate. Always confirm nutrition '
                'values before saving a log entry.',
          ),
        ],
      ),
    );
  }
}

/// "Manage account data": data export and clearing logs, with an inline
/// confirmation that needs the acknowledgement checkbox.
class ManageAccountDataCard extends StatelessWidget {
  const ManageAccountDataCard({
    super.key,
    required this.showDeleteConfirm,
    required this.isDeletionConfirmed,
    required this.onToggleDeleteConfirm,
    required this.onRequestDataExport,
    required this.onDeletionConfirmationChanged,
    required this.onCancelDeletion,
    required this.onConfirmDeleteLogs,
    this.isExporting = false,
  });

  final bool showDeleteConfirm;
  final bool isDeletionConfirmed;
  final VoidCallback onToggleDeleteConfirm;
  final VoidCallback onRequestDataExport;
  final ValueChanged<bool> onDeletionConfirmationChanged;
  final VoidCallback onCancelDeletion;
  final VoidCallback onConfirmDeleteLogs;
  final bool isExporting;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return PrivacySectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text('Manage account data', style: _cardTitleStyle(context)),
          ),
          SizedBox(height: v(14)),
          _LinkRow(
            title: 'Request data export',
            subtitle: isExporting
                ? 'Preparing your export…'
                : 'Request a copy of your account and diary data.',
            onTap: isExporting ? () {} : onRequestDataExport,
          ),
          _divider(context),
          Semantics(
            button: true,
            expanded: showDeleteConfirm,
            label:
                'Clear food & water logs. Permanently removes your logged '
                'meals and today’s hydration while keeping your account.',
            excludeSemantics: true,
            child: InkWell(
              onTap: onToggleDeleteConfirm,
              borderRadius: BorderRadius.circular(v(20)),
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: v(4)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.delete_outline_rounded,
                          color: AppColors.errorRed,
                          size: v(20),
                        ),
                        SizedBox(width: v(8)),
                        Expanded(
                          child: Text(
                            'Clear food & water logs',
                            style: _rowTitleStyle(
                              context,
                              color: AppColors.errorRed,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: v(6)),
                    Text(
                      'Permanently removes your logged meals and today’s '
                      'hydration while keeping your account. This cannot be '
                      'undone.',
                      style: _bodyStyle(context),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (showDeleteConfirm) ...[
            SizedBox(height: v(16)),
            _DeleteConfirmBox(
              acknowledged: isDeletionConfirmed,
              onAcknowledgedChanged: onDeletionConfirmationChanged,
              onCancel: onCancelDeletion,
              onDelete: onConfirmDeleteLogs,
            ),
          ],
        ],
      ),
    );
  }
}

/// Peach confirmation box: the acknowledgement checkbox, Cancel and Delete
/// (enabled only after the box is ticked).
class _DeleteConfirmBox extends StatelessWidget {
  const _DeleteConfirmBox({
    required this.acknowledged,
    required this.onAcknowledgedChanged,
    required this.onCancel,
    required this.onDelete,
  });

  final bool acknowledged;
  final ValueChanged<bool> onAcknowledgedChanged;
  final VoidCallback onCancel;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final buttonText = TextStyle(
      fontSize: AppResponsive.font(context, 16),
      fontWeight: FontWeight.w700,
    );
    return Container(
      padding: EdgeInsets.fromLTRB(v(16), v(16), v(16), v(16)),
      decoration: BoxDecoration(
        color: AppColors.peach.withValues(alpha: .6),
        borderRadius: BorderRadius.circular(v(24)),
        border: Border.all(color: AppColors.peach),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text('Confirm log deletion', style: _rowTitleStyle(context)),
          ),
          SizedBox(height: v(10)),
          Text(
            'Your diary meals and today’s hydration count would be '
            'permanently cleared. Confirm only if you want to clear them.',
            style: _bodyStyle(context),
          ),
          SizedBox(height: v(10)),
          MergeSemantics(
            child: InkWell(
              onTap: () => onAcknowledgedChanged(!acknowledged),
              borderRadius: BorderRadius.circular(v(12)),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: v(44)),
                child: Row(
                  children: [
                    Checkbox(
                      value: acknowledged,
                      onChanged: (value) =>
                          onAcknowledgedChanged(value ?? false),
                      activeColor: AppColors.green,
                      side: const BorderSide(color: AppColors.borderGreen),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    SizedBox(width: v(4)),
                    Expanded(
                      child: Text(
                        'I understand this is permanent and irreversible',
                        style: TextStyle(
                          color: AppColors.darkGreen,
                          fontSize: AppResponsive.font(context, 14),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: v(10)),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: v(50),
                  child: OutlinedButton(
                    onPressed: onCancel,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.darkGreen,
                      side: const BorderSide(color: AppColors.borderGreen),
                      shape: const StadiumBorder(),
                    ),
                    child: Text('Cancel', style: buttonText),
                  ),
                ),
              ),
              SizedBox(width: v(12)),
              Expanded(
                child: SizedBox(
                  height: v(50),
                  child: OutlinedButton(
                    onPressed: acknowledged ? onDelete : null,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.errorRed,
                      disabledForegroundColor: AppColors.errorRed.withValues(
                        alpha: .45,
                      ),
                      backgroundColor: acknowledged
                          ? AppColors.errorRed.withValues(alpha: .08)
                          : Colors.transparent,
                      side: BorderSide(
                        color: AppColors.errorRed.withValues(
                          alpha: acknowledged ? .6 : .2,
                        ),
                      ),
                      shape: const StadiumBorder(),
                    ),
                    child: Text('Delete', style: buttonText),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
