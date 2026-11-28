import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';

/// Green rounded header with a back link to Profile & Settings (Figma 185:4986).
class PrivacyDataHeader extends StatelessWidget {
  const PrivacyDataHeader({super.key, required this.onBack});

  static const double baseHeight = 160;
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
        topInset + AppResponsive.value(context, 6),
        AppResponsive.value(context, 22),
        AppResponsive.value(context, 16),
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
                  vertical: AppResponsive.value(context, 6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                      size: AppResponsive.value(context, 20),
                    ),
                    SizedBox(width: AppResponsive.value(context, 6)),
                    Text(
                      'Profile & Settings',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: AppResponsive.font(context, 13),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 6)),
          Align(
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  'Privacy & data\nmanagement.',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: AppResponsive.font(context, 25),
                    fontWeight: FontWeight.w800,
                    height: 1.06,
                  ),
                ),
                SizedBox(height: AppResponsive.value(context, 6)),
                Text(
                  'Understand your data and your options.',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.softGreen,
                    fontSize: AppResponsive.font(context, 12),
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

/// Shared card surface matching the NutriVision light-green rounded cards.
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
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(AppResponsive.value(context, 18)),
      decoration: BoxDecoration(
        color: backgroundColor ?? AppColors.softGreen.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(AppResponsive.value(context, 24)),
        border: Border.all(
          color: AppColors.borderGreen.withValues(alpha: 0.32),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkGreen.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Top card overlapping the green header with a solid opaque background.
class ViewYourDataCard extends StatelessWidget {
  const ViewYourDataCard({
    super.key,
    required this.summarySubtitle,
    required this.onOpenFoodDiary,
  });

  static const double baseHeight = 122;

  final String summarySubtitle;
  final VoidCallback onOpenFoodDiary;

  @override
  Widget build(BuildContext context) {
    return PrivacySectionCard(
      backgroundColor: AppColors.softGreen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'View your data',
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 16),
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 12)),
          InkWell(
            onTap: onOpenFoodDiary,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: EdgeInsets.symmetric(
                vertical: AppResponsive.value(context, 4),
              ),
              child: Row(
                children: [
                  Container(
                    width: AppResponsive.value(context, 38),
                    height: AppResponsive.value(context, 38),
                    decoration: BoxDecoration(
                      color: AppColors.cream.withValues(alpha: 0.75),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.edit_note_rounded,
                      color: AppColors.darkGreen,
                      size: AppResponsive.value(context, 20),
                    ),
                  ),
                  SizedBox(width: AppResponsive.value(context, 12)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Open food diary',
                          style: TextStyle(
                            color: AppColors.darkGreen,
                            fontSize: AppResponsive.font(context, 14),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: AppResponsive.value(context, 2)),
                        Text(
                          summarySubtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.mutedGreen,
                            fontSize: AppResponsive.font(context, 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.darkGreen,
                    size: AppResponsive.value(context, 20),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Card for AI context, anonymous diagnostics, and disclosures.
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Privacy & AI data',
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 16),
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 12)),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Use goals & intake in AI assistant',
                      style: TextStyle(
                        color: AppColors.darkGreen,
                        fontSize: AppResponsive.font(context, 13),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: AppResponsive.value(context, 4)),
                    Text(
                      'Tailors meal scans and AI suggestions to your daily targets and allergies.',
                      style: TextStyle(
                        color: AppColors.mutedGreen,
                        fontSize: AppResponsive.font(context, 12),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 10)),
              Switch(
                value: allowAiContext,
                onChanged: onToggleAiContext,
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
          Padding(
            padding: EdgeInsets.symmetric(
              vertical: AppResponsive.value(context, 12),
            ),
            child: Divider(
              height: 1,
              color: AppColors.borderGreen.withValues(alpha: 0.45),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Share anonymous usage diagnostics',
                      style: TextStyle(
                        color: AppColors.darkGreen,
                        fontSize: AppResponsive.font(context, 13),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: AppResponsive.value(context, 4)),
                    Text(
                      'Helps improve food recognition & scanner reliability.',
                      style: TextStyle(
                        color: AppColors.mutedGreen,
                        fontSize: AppResponsive.font(context, 12),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: AppResponsive.value(context, 10)),
              Switch(
                value: shareAnonymousAnalytics,
                onChanged: onToggleDiagnostics,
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
          Padding(
            padding: EdgeInsets.symmetric(
              vertical: AppResponsive.value(context, 12),
            ),
            child: Divider(
              height: 1,
              color: AppColors.borderGreen.withValues(alpha: 0.45),
            ),
          ),
          Text(
            'Review AI estimates',
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 13),
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 4)),
          Text(
            'Nutritional totals from scanner detection and AI guidance are estimates. Always review foods and portions before saving.',
            style: TextStyle(
              color: AppColors.mutedGreen,
              fontSize: AppResponsive.font(context, 12),
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

/// Card for data export requests and inline log-deletion confirmation (Figma 185:4986).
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
  });

  final bool showDeleteConfirm;
  final bool isDeletionConfirmed;
  final VoidCallback onToggleDeleteConfirm;
  final VoidCallback onRequestDataExport;
  final ValueChanged<bool> onDeletionConfirmationChanged;
  final VoidCallback onCancelDeletion;
  final VoidCallback onConfirmDeleteLogs;

  @override
  Widget build(BuildContext context) {
    return PrivacySectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Manage account data',
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 16),
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 12)),
          InkWell(
            onTap: onRequestDataExport,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: EdgeInsets.symmetric(
                vertical: AppResponsive.value(context, 6),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Request data export',
                          style: TextStyle(
                            color: AppColors.darkGreen,
                            fontSize: AppResponsive.font(context, 14),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: AppResponsive.value(context, 2)),
                        Text(
                          'Request a copy of your account and diary data.',
                          style: TextStyle(
                            color: AppColors.mutedGreen,
                            fontSize: AppResponsive.font(context, 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.darkGreen,
                    size: AppResponsive.value(context, 20),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              vertical: AppResponsive.value(context, 12),
            ),
            child: Divider(
              height: 1,
              color: AppColors.borderGreen.withValues(alpha: 0.45),
            ),
          ),
          InkWell(
            onTap: onToggleDeleteConfirm,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: EdgeInsets.symmetric(
                vertical: AppResponsive.value(context, 4),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Clear food & water logs',
                          style: TextStyle(
                            color: AppColors.errorRed,
                            fontSize: AppResponsive.font(context, 14),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: AppResponsive.value(context, 4)),
                        Text(
                          'Permanently removes your logged meals and today\'s hydration while keeping your account.',
                          style: TextStyle(
                            color: AppColors.mutedGreen,
                            fontSize: AppResponsive.font(context, 12),
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    showDeleteConfirm
                        ? Icons.expand_less_rounded
                        : Icons.chevron_right_rounded,
                    color: AppColors.errorRed,
                    size: AppResponsive.value(context, 20),
                  ),
                ],
              ),
            ),
          ),
          if (showDeleteConfirm) ...[
            SizedBox(height: AppResponsive.value(context, 14)),
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(AppResponsive.value(context, 16)),
              decoration: BoxDecoration(
                color: AppColors.peach.withValues(alpha: 0.42),
                borderRadius: BorderRadius.circular(
                  AppResponsive.value(context, 18),
                ),
                border: Border.all(
                  color: AppColors.errorRed.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Confirm log deletion',
                    style: TextStyle(
                      color: AppColors.errorRed,
                      fontSize: AppResponsive.font(context, 13.5),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: AppResponsive.value(context, 6)),
                  Text(
                    'Your diary meals and today\'s hydration count will be permanently cleared. This cannot be undone.',
                    style: TextStyle(
                      color: AppColors.mutedGreen,
                      fontSize: AppResponsive.font(context, 12),
                      height: 1.35,
                    ),
                  ),
                  SizedBox(height: AppResponsive.value(context, 10)),
                  InkWell(
                    onTap: () =>
                        onDeletionConfirmationChanged(!isDeletionConfirmed),
                    borderRadius: BorderRadius.circular(8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 22,
                          height: 22,
                          child: Checkbox(
                            value: isDeletionConfirmed,
                            onChanged: (v) =>
                                onDeletionConfirmationChanged(v ?? false),
                            activeColor: AppColors.errorRed,
                            side: const BorderSide(
                              color: AppColors.borderGreen,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        ),
                        SizedBox(width: AppResponsive.value(context, 8)),
                        Expanded(
                          child: Text(
                            'I understand this is permanent and irreversible',
                            style: TextStyle(
                              color: AppColors.darkGreen,
                              fontSize: AppResponsive.font(context, 11.5),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: AppResponsive.value(context, 12)),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: AppResponsive.value(context, 42),
                          child: OutlinedButton(
                            onPressed: onCancelDeletion,
                            style: OutlinedButton.styleFrom(
                              backgroundColor: AppColors.cream,
                              foregroundColor: AppColors.darkGreen,
                              side: const BorderSide(
                                color: AppColors.borderGreen,
                              ),
                              shape: const StadiumBorder(),
                            ),
                            child: Text(
                              'Cancel',
                              style: TextStyle(
                                fontSize: AppResponsive.font(context, 13),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: AppResponsive.value(context, 10)),
                      Expanded(
                        child: SizedBox(
                          height: AppResponsive.value(context, 42),
                          child: FilledButton(
                            onPressed: isDeletionConfirmed
                                ? onConfirmDeleteLogs
                                : null,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.peach,
                              disabledBackgroundColor: AppColors.peach
                                  .withValues(alpha: 0.45),
                              foregroundColor: AppColors.errorRed,
                              disabledForegroundColor: AppColors.errorRed
                                  .withValues(alpha: 0.45),
                              side: BorderSide(
                                color: AppColors.errorRed.withValues(
                                  alpha: isDeletionConfirmed ? 0.35 : 0.15,
                                ),
                              ),
                              shape: const StadiumBorder(),
                            ),
                            child: Text(
                              'Delete',
                              style: TextStyle(
                                fontSize: AppResponsive.font(context, 13),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
