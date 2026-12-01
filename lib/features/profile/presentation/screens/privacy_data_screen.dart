import 'dart:convert';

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
import '../../../auth/domain/entities/reauth_method.dart';
import '../../../auth/presentation/bloc/email_verification_bloc.dart';
import '../../../../core/widgets/app_flow_header.dart';
import '../bloc/profile_bloc.dart';
import '../widgets/privacy_data_widgets.dart';
import '../widgets/profile_widgets.dart';

/// Privacy & Data Management (Figma "Privacy & Data Management", 206:5750,
/// route `profile-privacy`): the food diary link, AI and diagnostics
/// switches, the local data export and clearing food & water logs.
class PrivacyDataScreen extends StatefulWidget {
  const PrivacyDataScreen({super.key});

  /// Header height below the status bar at the 390 reference width.
  static const double headerHeight = 160;

  /// How far the green header continues behind the first card.
  static const double cardOverlap = 38;

  @override
  State<PrivacyDataScreen> createState() => _PrivacyDataScreenState();
}

class _PrivacyDataScreenState extends State<PrivacyDataScreen> {
  bool _showDeleteConfirm = false;
  bool _acknowledgeDelete = false;
  bool _showAccountDeleteConfirm = false;
  bool _acknowledgeAccountDelete = false;
  bool _exporting = false;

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

  void _goBack() {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else {
      router?.goNamed('profile');
    }
  }

  void _closeDeleteConfirm() => setState(() {
    _showDeleteConfirm = false;
    _acknowledgeDelete = false;
  });

  void _closeAccountDeleteConfirm() => setState(() {
    _showAccountDeleteConfirm = false;
    _acknowledgeAccountDelete = false;
  });

  /// Confirms the user's identity, then deletes the account: a password
  /// account enters its password; a Google account chooses itself again in
  /// the Google sign-in that the deletion opens.
  Future<void> _confirmDeleteAccount() async {
    final bloc = _maybeBloc();
    if (bloc == null) return;
    switch (bloc.reauthMethod) {
      case ReauthMethod.password:
        final password = await showDialog<String>(
          context: context,
          builder: (_) => const DeleteAccountPasswordDialog(),
        );
        if (password == null || password.isEmpty) return;
        bloc.add(ProfileAccountDeletionRequested(password: password));
      case ReauthMethod.google:
        bloc.add(const ProfileAccountDeletionRequested());
      case null:
        AppToast.show(
          context,
          message: 'Sign in again to delete your account.',
          type: AppToastType.warning,
        );
    }
  }

  Future<void> _showExportDialog(Map<String, dynamic> snapshot) async {
    final pretty = const JsonEncoder.withIndent('  ').convert(snapshot);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        double v(double base) => AppResponsive.value(dialogContext, base);
        return AlertDialog(
          backgroundColor: AppColors.cream,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(v(24)),
          ),
          title: Text(
            'Your NutriVision export',
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(dialogContext, 18),
              fontWeight: FontWeight.w800,
            ),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Container(
                padding: EdgeInsets.all(v(12)),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(v(14)),
                  border: Border.all(color: AppColors.borderGreen),
                ),
                child: SelectableText(
                  pretty,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: AppResponsive.font(dialogContext, 11),
                    color: AppColors.darkGreen,
                  ),
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: pretty));
                Navigator.of(dialogContext).pop();
                AppToast.show(
                  context,
                  message: 'Export copied to the clipboard.',
                  type: AppToastType.success,
                );
              },
              child: const Text(
                'Copy JSON',
                style: TextStyle(color: AppColors.darkGreen),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.green,
                foregroundColor: Colors.white,
              ),
              child: const Text('Done'),
            ),
          ],
        );
      },
    );
  }

  void _onProfileChanged(BuildContext context, ProfileState state) {
    final error = state.errorMessage;
    if (error != null) {
      setState(() => _exporting = false);
      AppToast.show(context, message: error, type: AppToastType.error);
    } else if (_exporting && state.exportedSnapshot != null) {
      setState(() => _exporting = false);
      _showExportDialog(state.exportedSnapshot!);
    } else if (state.feedbackMessage?.toLowerCase().contains('cleared') ??
        false) {
      AppToast.show(
        context,
        message: state.feedbackMessage!,
        type: AppToastType.success,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenHeader,
      child: BlocConsumer<ProfileBloc, ProfileState>(
        listenWhen: (previous, current) =>
            current.errorMessage != null ||
            current.feedbackMessage != null ||
            current.exportedSnapshot != previous.exportedSnapshot,
        listener: _onProfileChanged,
        builder: (context, state) => AppOverlayScaffold(
          header: AppFlowHeader(
            title: 'Privacy & data management.',
            subtitle: 'Understand your data and your options.',
            backLabel: 'Profile & Settings',
            bodyHeight: PrivacyDataScreen.headerHeight,
            titleMaxLines: 2,
            onBack: _goBack,
          ),
          foregrounds: const [ProfileFloatingNavBar()],
          body: _buildBody(context, state),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, ProfileState state) {
    double v(double base) => AppResponsive.value(context, base);
    final overlap = v(PrivacyDataScreen.cardOverlap);
    final settings = state.settings;
    final bloc = _maybeBloc();

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        0,
        AppOverlayScaffold.contentTop(context, PrivacyDataScreen.headerHeight) -
            overlap,
        0,
        AppFloatingNavigationBar.bottomOffset(context) + v(96),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The green header continues behind the top of the first card.
          Stack(
            children: [
              Container(
                height: overlap * 2,
                decoration: BoxDecoration(
                  color: AppColors.green,
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(v(48)),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(v(20), overlap, v(20), 0),
                child: ViewYourDataCard(
                  onOpenFoodDiary: () =>
                      GoRouter.maybeOf(context)?.pushNamed('food-diary'),
                ),
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: v(20)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _EmailVerificationSection(),
                SizedBox(height: v(16)),
                PrivacyAndAiDataCard(
                  allowAiContext: settings.allowAiContext,
                  shareAnonymousAnalytics: settings.shareAnonymousAnalytics,
                  onToggleAiContext: (value) => bloc?.add(
                    ProfileSettingsUpdated(
                      settings.copyWith(allowAiContext: value),
                    ),
                  ),
                  onToggleDiagnostics: (value) => bloc?.add(
                    ProfileSettingsUpdated(
                      settings.copyWith(shareAnonymousAnalytics: value),
                    ),
                  ),
                ),
                SizedBox(height: v(16)),
                ManageAccountDataCard(
                  showDeleteConfirm: _showDeleteConfirm,
                  isDeletionConfirmed: _acknowledgeDelete,
                  isExporting: _exporting,
                  onToggleDeleteConfirm: () => _showDeleteConfirm
                      ? _closeDeleteConfirm()
                      : setState(() {
                          _showDeleteConfirm = true;
                          _showAccountDeleteConfirm = false;
                          _acknowledgeAccountDelete = false;
                        }),
                  onRequestDataExport: () {
                    setState(() => _exporting = true);
                    bloc?.add(const ProfileExportRequested());
                  },
                  onDeletionConfirmationChanged: (value) =>
                      setState(() => _acknowledgeDelete = value),
                  onCancelDeletion: _closeDeleteConfirm,
                  onConfirmDeleteLogs: () {
                    bloc?.add(const ProfileClearDataRequested());
                    _closeDeleteConfirm();
                  },
                  showAccountDeleteConfirm: _showAccountDeleteConfirm,
                  isAccountDeletionConfirmed: _acknowledgeAccountDelete,
                  isDeletingAccount: state.isDeletingAccount,
                  onToggleAccountDeleteConfirm: () => _showAccountDeleteConfirm
                      ? _closeAccountDeleteConfirm()
                      : setState(() {
                          _showAccountDeleteConfirm = true;
                          _showDeleteConfirm = false;
                          _acknowledgeDelete = false;
                        }),
                  onAccountDeletionConfirmationChanged: (value) =>
                      setState(() => _acknowledgeAccountDelete = value),
                  onCancelAccountDeletion: _closeAccountDeleteConfirm,
                  onConfirmDeleteAccount: bloc?.deleteAccount == null
                      ? null
                      : _confirmDeleteAccount,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The "Verify your email" card while the signed-in password account's
/// email is not verified; nothing for verified and Google accounts (or when
/// no [EmailVerificationBloc] is provided).
class _EmailVerificationSection extends StatefulWidget {
  const _EmailVerificationSection();

  @override
  State<_EmailVerificationSection> createState() =>
      _EmailVerificationSectionState();
}

class _EmailVerificationSectionState extends State<_EmailVerificationSection> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _maybeBloc()?.add(const EmailVerificationStarted());
    });
  }

  EmailVerificationBloc? _maybeBloc() {
    try {
      return BlocProvider.of<EmailVerificationBloc>(context, listen: false);
    } on FlutterError {
      return null;
    }
  }

  void _showFeedback(BuildContext context, EmailVerificationState state) {
    final (message, type) = switch (state.feedback) {
      EmailVerificationFeedback.sent => (
        'Verification email sent to ${state.email}.',
        AppToastType.success,
      ),
      EmailVerificationFeedback.sendFailed => (
        state.feedbackMessage ?? "We couldn't send the email. Try again.",
        AppToastType.error,
      ),
      EmailVerificationFeedback.verified => (
        'Your email is verified.',
        AppToastType.success,
      ),
      EmailVerificationFeedback.stillUnverified => (
        'Not verified yet. Open the link in the email, then try again.',
        AppToastType.info,
      ),
      null => (null, AppToastType.info),
    };
    if (message != null) {
      AppToast.show(context, message: message, type: type);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bloc = _maybeBloc();
    if (bloc == null) return const SizedBox.shrink();
    return BlocConsumer<EmailVerificationBloc, EmailVerificationState>(
      bloc: bloc,
      listenWhen: (previous, current) =>
          previous.feedbackId != current.feedbackId,
      listener: _showFeedback,
      builder: (context, state) {
        if (!state.needsVerification) return const SizedBox.shrink();
        return Padding(
          padding: EdgeInsets.only(top: AppResponsive.value(context, 16)),
          child: EmailVerificationCard(
            email: state.email,
            isSending: state.isSending,
            isChecking: state.isChecking,
            onResend: () => bloc.add(const EmailVerificationResendRequested()),
            onCheck: () => bloc.add(const EmailVerificationCheckRequested()),
          ),
        );
      },
    );
  }
}
