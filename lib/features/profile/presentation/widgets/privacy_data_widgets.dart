import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';

// Privacy & Data Management sections, matching the Figma "Privacy & Data
// Management" frame (206:5750) at the 390 reference width. See
// docs/figma/profile/privacy-data-management/design-notes.md. The header is
// the shared AppFlowHeader.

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
                'Lets the AI assistant use your daily targets, daily totals, '
                'diet and allergies to answer. They are sent to the AI '
                'service with your question; your name and email never are.',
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
            title: 'How your data is used',
            body:
                'The AI assistant answers with Gemini. Only your questions '
                'and, if you allow it above, your targets, daily totals, diet '
                'and allergies are sent. A meal photo you scan is sent to '
                'Gemini only after you allow it, and NutriVision does not '
                'save it.',
          ),
          _divider(context),
          const _InfoBlock(
            title: 'Review AI estimates',
            body:
                'AI answers and nutrition values can be inaccurate. Confirm '
                'values before saving a log entry, and read ingredient labels '
                'for allergens.',
          ),
        ],
      ),
    );
  }
}

/// "Manage account data": data export, clearing logs, and deleting the
/// account, each destructive action with an inline confirmation that needs
/// the acknowledgement checkbox.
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
    this.showAccountDeleteConfirm = false,
    this.isAccountDeletionConfirmed = false,
    this.isDeletingAccount = false,
    this.onToggleAccountDeleteConfirm,
    this.onAccountDeletionConfirmationChanged,
    this.onCancelAccountDeletion,
    this.onConfirmDeleteAccount,
  });

  final bool showDeleteConfirm;
  final bool isDeletionConfirmed;
  final VoidCallback onToggleDeleteConfirm;
  final VoidCallback onRequestDataExport;
  final ValueChanged<bool> onDeletionConfirmationChanged;
  final VoidCallback onCancelDeletion;
  final VoidCallback onConfirmDeleteLogs;
  final bool isExporting;

  /// Account deletion; the section is shown only when
  /// [onConfirmDeleteAccount] is set.
  final bool showAccountDeleteConfirm;
  final bool isAccountDeletionConfirmed;
  final bool isDeletingAccount;
  final VoidCallback? onToggleAccountDeleteConfirm;
  final ValueChanged<bool>? onAccountDeletionConfirmationChanged;
  final VoidCallback? onCancelAccountDeletion;
  final VoidCallback? onConfirmDeleteAccount;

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
          _DangerRow(
            icon: Icons.delete_outline_rounded,
            title: 'Clear food & water logs',
            body:
                'Permanently removes your logged meals and water history '
                'while keeping your account. This cannot be undone.',
            expanded: showDeleteConfirm,
            onTap: onToggleDeleteConfirm,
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
          if (onConfirmDeleteAccount != null) ...[
            _divider(context),
            _DangerRow(
              icon: Icons.person_remove_outlined,
              title: 'Delete account',
              body:
                  'Permanently deletes your account and all of its data on '
                  'every device. This cannot be undone.',
              expanded: showAccountDeleteConfirm,
              onTap: onToggleAccountDeleteConfirm ?? () {},
            ),
            if (showAccountDeleteConfirm) ...[
              SizedBox(height: v(16)),
              _DeleteConfirmBox(
                title: 'Confirm account deletion',
                message:
                    'Your account, profile, goals, meals, water, plans, '
                    'saved recipes, and chat on this device would be '
                    'permanently deleted. You will need to confirm it’s you.',
                deleteLabel: 'Delete account',
                busy: isDeletingAccount,
                acknowledged: isAccountDeletionConfirmed,
                onAcknowledgedChanged:
                    onAccountDeletionConfirmationChanged ?? (_) {},
                onCancel: onCancelAccountDeletion ?? () {},
                onDelete: onConfirmDeleteAccount!,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// A red, tappable row for a destructive action that expands its
/// confirmation box.
class _DangerRow extends StatelessWidget {
  const _DangerRow({
    required this.icon,
    required this.title,
    required this.body,
    required this.expanded,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String body;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Semantics(
      button: true,
      expanded: expanded,
      label: '$title. $body',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(v(20)),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: v(4)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: AppColors.errorRed, size: v(20)),
                  SizedBox(width: v(8)),
                  Expanded(
                    child: Text(
                      title,
                      style: _rowTitleStyle(context, color: AppColors.errorRed),
                    ),
                  ),
                ],
              ),
              SizedBox(height: v(6)),
              Text(body, style: _bodyStyle(context)),
            ],
          ),
        ),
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
    this.title = 'Confirm log deletion',
    this.message =
        'Your diary meals and water history would be permanently cleared. '
        'Confirm only if you want to clear them.',
    this.deleteLabel = 'Delete',
    this.busy = false,
  });

  final bool acknowledged;
  final ValueChanged<bool> onAcknowledgedChanged;
  final VoidCallback onCancel;
  final VoidCallback onDelete;
  final String title;
  final String message;
  final String deleteLabel;

  /// While the action runs: both buttons are disabled and Delete shows
  /// progress.
  final bool busy;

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
            child: Text(title, style: _rowTitleStyle(context)),
          ),
          SizedBox(height: v(10)),
          Text(message, style: _bodyStyle(context)),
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
                    onPressed: busy ? null : onCancel,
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
                    onPressed: acknowledged && !busy ? onDelete : null,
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
                    child: busy
                        ? SizedBox.square(
                            dimension: v(20),
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.errorRed,
                              semanticsLabel: 'Deleting',
                            ),
                          )
                        : FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(deleteLabel, style: buttonText),
                          ),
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

/// Asks for the account password before the account is deleted; returns
/// the password, or null when cancelled.
class DeleteAccountPasswordDialog extends StatefulWidget {
  const DeleteAccountPasswordDialog({super.key});

  @override
  State<DeleteAccountPasswordDialog> createState() =>
      _DeleteAccountPasswordDialogState();
}

class _DeleteAccountPasswordDialogState
    extends State<DeleteAccountPasswordDialog> {
  final _controller = TextEditingController();
  bool _obscured = true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final password = _controller.text;
    if (password.isEmpty) return;
    Navigator.of(context).pop(password);
  }

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return AlertDialog(
      backgroundColor: AppColors.cream,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(v(24))),
      title: Text(
        'Confirm it’s you',
        style: TextStyle(
          color: AppColors.darkGreen,
          fontSize: AppResponsive.font(context, 18),
          fontWeight: FontWeight.w800,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Enter your password to permanently delete your account and all '
            'of its data.',
            style: _bodyStyle(context),
          ),
          SizedBox(height: v(14)),
          TextField(
            controller: _controller,
            autofocus: true,
            obscureText: _obscured,
            autofillHints: const [AutofillHints.password],
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Password',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(v(14)),
              ),
              suffixIcon: IconButton(
                tooltip: _obscured ? 'Show password' : 'Hide password',
                icon: Icon(
                  _obscured
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () => setState(() => _obscured = !_obscured),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'Cancel',
            style: TextStyle(color: AppColors.darkGreen),
          ),
        ),
        FilledButton(
          onPressed: _controller.text.isEmpty ? null : _submit,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.errorRed,
            foregroundColor: Colors.white,
          ),
          child: const Text('Delete account'),
        ),
      ],
    );
  }
}

/// "Verify your email": shown only while a password account's email is not
/// verified. The app stays usable; the card offers to send the link again
/// and to check after the user opened it.
class EmailVerificationCard extends StatelessWidget {
  const EmailVerificationCard({
    super.key,
    required this.email,
    required this.isSending,
    required this.isChecking,
    required this.onResend,
    required this.onCheck,
  });

  final String email;
  final bool isSending;
  final bool isChecking;
  final VoidCallback onResend;
  final VoidCallback onCheck;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final busy = isSending || isChecking;
    final buttonText = TextStyle(
      fontSize: AppResponsive.font(context, 14),
      fontWeight: FontWeight.w700,
    );
    Widget progress(String label) => SizedBox.square(
      dimension: v(18),
      child: CircularProgressIndicator(
        strokeWidth: 2,
        color: AppColors.darkGreen,
        semanticsLabel: label,
      ),
    );
    return PrivacySectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.mark_email_unread_outlined,
                color: AppColors.darkGreen,
                size: v(24),
              ),
              SizedBox(width: v(10)),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    'Verify your email',
                    style: _cardTitleStyle(context),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: v(10)),
          Text(
            email.isEmpty
                ? 'We sent you a verification link. Open it to confirm '
                      'your email; it helps you recover your account.'
                : 'We sent a verification link to $email. Open it to '
                      'confirm your email; it helps you recover your account.',
            style: _bodyStyle(context),
          ),
          SizedBox(height: v(14)),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: v(48),
                  child: OutlinedButton(
                    onPressed: busy ? null : onResend,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.darkGreen,
                      side: const BorderSide(color: AppColors.borderGreen),
                      shape: const StadiumBorder(),
                    ),
                    child: isSending
                        ? progress('Sending')
                        : FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Resend email', style: buttonText),
                          ),
                  ),
                ),
              ),
              SizedBox(width: v(12)),
              Expanded(
                child: SizedBox(
                  height: v(48),
                  child: FilledButton(
                    onPressed: busy ? null : onCheck,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.green,
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                    ),
                    child: isChecking
                        ? progress('Checking')
                        : FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text("I've verified", style: buttonText),
                          ),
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
