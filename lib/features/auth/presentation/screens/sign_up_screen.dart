import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_action_button.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../domain/entities/auth_limits.dart';
import '../bloc/auth_session_bloc.dart';
import '../cubit/sign_up_cubit.dart';
import '../utils/auth_navigation.dart';
import '../utils/auth_validation.dart';
import '../widgets/auth_header.dart';
import '../widgets/auth_link_text.dart';
import '../widgets/google_sign_in_button.dart';
import '../widgets/sign_up_widgets.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _passwordFocusNode = FocusNode();
  final _confirmPasswordFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _emailController.addListener(_refreshFormFeedback);
    _passwordController.addListener(_refreshFormFeedback);
    _confirmPasswordController.addListener(_refreshFormFeedback);
    _passwordFocusNode.addListener(_refreshFormFeedback);
    _confirmPasswordFocusNode.addListener(_refreshFormFeedback);
  }

  void _refreshFormFeedback() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _passwordFocusNode.dispose();
    _confirmPasswordFocusNode.dispose();
    super.dispose();
  }

  bool get _passwordHasText => _passwordController.text.isNotEmpty;

  bool get _confirmPasswordHasText =>
      _confirmPasswordController.text.isNotEmpty;

  bool get _passwordsMatch =>
      _passwordHasText &&
      _confirmPasswordHasText &&
      _passwordController.text == _confirmPasswordController.text;

  /// Same consent rule as email sign-up: the checkbox must be ticked.
  void _continueWithGoogle(BuildContext context) {
    if (!context.read<SignUpCubit>().state.isTermsAccepted) {
      AppToast.show(
        context,
        message: 'Please accept the terms to continue.',
        type: AppToastType.warning,
      );
      return;
    }
    // The terms were accepted with the checkbox above.
    context.read<AuthSessionBloc>().add(
      const GoogleSignInRequested(termsAccepted: true),
    );
  }

  Future<void> _createAccount(BuildContext context) async {
    final formState = context.read<SignUpCubit>().state;
    final error = AuthValidation.validateSignUp(
      name: _nameController.text,
      email: _emailController.text,
      password: _passwordController.text,
      confirmPassword: _confirmPasswordController.text,
      termsAccepted: formState.isTermsAccepted,
    );
    if (error != null) {
      AppToast.show(context, message: error, type: AppToastType.error);
      return;
    }

    context.read<AuthSessionBloc>().add(
      SignUpRequested(
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SignUpCubit(),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppSystemUi.greenHeader,
        child: BlocListener<AuthSessionBloc, AuthSessionState>(
          listener: (context, state) {
            if (!AuthNavigation.isActive(context)) return;
            if (state.status == AuthSessionStatus.signedIn) {
              AuthNavigation.afterSignIn(context, state);
            } else if (state.status == AuthSessionStatus.termsRequired) {
              AuthNavigation.askForTerms(context);
            } else if (state.status == AuthSessionStatus.signedOut &&
                (state.message?.isNotEmpty ?? false)) {
              AppToast.show(
                context,
                message: state.message!,
                type: AuthNavigation.signedOutMessageType(state.message!),
              );
            } else if (state.status == AuthSessionStatus.failure) {
              AppToast.show(
                context,
                message: state.message ?? 'Unable to create account.',
                type: AppToastType.error,
              );
            }
          },
          child: AppOverlayScaffold(
            header: AuthHeader(
              title: 'A fresh start, for you.',
              subtitle: 'Create your account. Make room for better habits.',
              onBack: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/welcome');
                }
              },
            ),
            body: Padding(
              padding: EdgeInsets.fromLTRB(
                AppResponsive.value(context, 20),
                0,
                AppResponsive.value(context, 20),
                0,
              ),
              child: BlocBuilder<SignUpCubit, SignUpState>(
                builder: (context, state) {
                  double v(double base) => AppResponsive.value(context, base);
                  return CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.only(
                          top:
                              AppOverlayScaffold.contentTop(
                                context,
                                AuthHeader.height,
                              ) +
                              AppResponsive.value(context, 24),
                        ),
                        sliver: SliverFillRemaining(
                          hasScrollBody: false,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              AppTextField(
                                label: 'Name',
                                hintText: 'Enter your name',
                                controller: _nameController,
                                maxLength: AuthLimits.maxNameLength,
                                maxLengthMessage:
                                    AuthValidation.nameTooLongMessage,
                                suffixIcon: const Icon(
                                  Icons.person_outline,
                                  color: AppColors.green,
                                  size: 20,
                                ),
                              ),
                              SizedBox(height: v(14)),
                              AppTextField(
                                label: 'Email',
                                hintText: 'Enter your email',
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                // Figma: a check replaces the mail icon once the email is valid.
                                suffixIcon: Icon(
                                  AuthValidation.isValidEmail(
                                        _emailController.text.trim(),
                                      )
                                      ? Icons.check_rounded
                                      : Icons.mail_outline,
                                  color: AppColors.green,
                                  size: 20,
                                ),
                              ),
                              SizedBox(height: v(14)),
                              AppTextField(
                                label: 'Password',
                                hintText: '••••••••••••',
                                controller: _passwordController,
                                focusNode: _passwordFocusNode,
                                obscureText: !state.isPasswordVisible,
                                onToggleObscure: context
                                    .read<SignUpCubit>()
                                    .togglePasswordVisibility,
                              ),
                              SizedBox(height: v(7)),
                              Text(
                                'Use at least 8 characters with a letter and '
                                'a number.',
                                style: TextStyle(
                                  color: AppColors.mutedGreen,
                                  fontSize: AppResponsive.font(context, 12),
                                ),
                              ),
                              SizedBox(height: v(12)),
                              AppTextField(
                                label: 'Confirm password',
                                hintText: '••••••••••••',
                                controller: _confirmPasswordController,
                                focusNode: _confirmPasswordFocusNode,
                                obscureText: !state.isConfirmPasswordVisible,
                                onToggleObscure: context
                                    .read<SignUpCubit>()
                                    .toggleConfirmPasswordVisibility,
                              ),
                              AnimatedSize(
                                duration: const Duration(milliseconds: 180),
                                curve: Curves.easeOut,
                                child: _confirmPasswordHasText
                                    ? Padding(
                                        padding: EdgeInsets.only(top: v(13)),
                                        child: PasswordMatchHint(
                                          matches: _passwordsMatch,
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                              SizedBox(height: v(12)),
                              TermsAgreement(
                                accepted: state.isTermsAccepted,
                                onToggle: context
                                    .read<SignUpCubit>()
                                    .toggleTerms,
                              ),
                              SizedBox(height: v(16)),
                              Text(
                                'Personal details come later, and they’re '
                                'optional.',
                                style: TextStyle(
                                  color: AppColors.mutedGreen,
                                  fontSize: AppResponsive.font(context, 11),
                                ),
                              ),
                              SizedBox(height: v(24)),
                              const Spacer(),
                              // Disabled while a request runs, so a double
                              // tap cannot submit twice.
                              BlocBuilder<AuthSessionBloc, AuthSessionState>(
                                buildWhen: (previous, current) =>
                                    previous.status != current.status,
                                builder: (context, session) => AppActionButton(
                                  label: 'Create account',
                                  onPressed:
                                      session.status ==
                                          AuthSessionStatus.loading
                                      ? null
                                      : () => _createAccount(context),
                                ),
                              ),
                              const AuthOrDivider(),
                              BlocBuilder<AuthSessionBloc, AuthSessionState>(
                                buildWhen: (previous, current) =>
                                    previous.status != current.status,
                                builder: (context, session) =>
                                    GoogleSignInButton(
                                      onPressed:
                                          session.status ==
                                              AuthSessionStatus.loading
                                          ? null
                                          : () => _continueWithGoogle(context),
                                    ),
                              ),
                              AuthFooterLink(
                                prompt: 'Already have an account?',
                                action: 'Sign In',
                                onPressed: () => context.go('/sign-in'),
                              ),
                              // Keeps the footer above the home indicator.
                              SizedBox(
                                height: math.max(
                                  MediaQuery.paddingOf(context).bottom,
                                  v(12),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
