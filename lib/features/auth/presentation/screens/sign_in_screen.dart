import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_action_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/app_toast.dart';
import '../bloc/auth_session_bloc.dart';
import '../cubit/sign_in_cubit.dart';
import '../utils/auth_navigation.dart';
import '../utils/auth_validation.dart';
import '../widgets/auth_header.dart';
import '../widgets/auth_link_text.dart';
import '../widgets/google_sign_in_button.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn(BuildContext context) async {
    final error = AuthValidation.validateSignIn(
      email: _emailController.text,
      password: _passwordController.text,
    );
    if (error != null) {
      AppToast.show(context, message: error, type: AppToastType.error);
      return;
    }

    context.read<AuthSessionBloc>().add(
      SignInRequested(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SignInCubit(),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppSystemUi.greenHeader,
        child: BlocListener<AuthSessionBloc, AuthSessionState>(
          listener: (context, state) {
            if (!AuthNavigation.isActive(context)) return;
            if (state.status == AuthSessionStatus.signedIn) {
              AuthNavigation.afterSignIn(context, state);
            } else if (state.status == AuthSessionStatus.termsRequired) {
              AuthNavigation.askForTerms(context);
            } else if (state.status == AuthSessionStatus.failure) {
              AppToast.show(
                context,
                message: state.message ?? 'Unable to sign in.',
                type: AppToastType.error,
              );
            } else if (state.status == AuthSessionStatus.signedOut &&
                state.message != null &&
                state.message!.isNotEmpty) {
              AppToast.show(
                context,
                message: state.message!,
                type: AuthNavigation.signedOutMessageType(state.message!),
              );
            }
          },
          child: AppOverlayScaffold(
            header: AuthHeader(
              title: 'Good to see you again.',
              subtitle: 'Your food, your goals, your everyday balance.',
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
              child: CustomScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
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
                            label: 'Email',
                            hintText: 'maya@example.com',
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            suffixIcon: const Icon(
                              Icons.mail_outline,
                              color: AppColors.green,
                              size: 17,
                            ),
                          ),
                          SizedBox(height: AppResponsive.value(context, 20)),
                          BlocBuilder<SignInCubit, SignInState>(
                            builder: (context, state) {
                              return AppTextField(
                                label: 'Password',
                                hintText: '••••••••••••',
                                controller: _passwordController,
                                obscureText: !state.isPasswordVisible,
                                onToggleObscure: context
                                    .read<SignInCubit>()
                                    .togglePasswordVisibility,
                              );
                            },
                          ),
                          SizedBox(height: AppResponsive.value(context, 6)),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () {
                                final emailCtrl = TextEditingController(
                                  text: _emailController.text.trim(),
                                );

                                showDialog<void>(
                                  context: context,
                                  builder: (dialogContext) => AlertDialog(
                                    backgroundColor: AppColors.cream,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(24),
                                    ),
                                    title: const Text(
                                      'Reset password',
                                      style: TextStyle(
                                        color: AppColors.darkGreen,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    content: SingleChildScrollView(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Enter your account email and '
                                            'we’ll send you a link to set a '
                                            'new password.',
                                            style: TextStyle(
                                              color: AppColors.mutedGreen,
                                              fontSize: AppResponsive.font(
                                                dialogContext,
                                                13,
                                              ),
                                            ),
                                          ),
                                          SizedBox(
                                            height: AppResponsive.value(
                                              dialogContext,
                                              12,
                                            ),
                                          ),
                                          AppTextField(
                                            label: 'Registered email',
                                            hintText: 'you@example.com',
                                            controller: emailCtrl,
                                            keyboardType:
                                                TextInputType.emailAddress,
                                          ),
                                        ],
                                      ),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.of(dialogContext).pop(),
                                        child: const Text(
                                          'Cancel',
                                          style: TextStyle(
                                            color: AppColors.mutedGreen,
                                          ),
                                        ),
                                      ),
                                      FilledButton(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: AppColors.green,
                                        ),
                                        onPressed: () {
                                          final email = emailCtrl.text.trim();
                                          if (!AuthValidation.isValidEmail(
                                            email,
                                          )) {
                                            AppToast.show(
                                              dialogContext,
                                              message:
                                                  'Enter a valid registered email.',
                                              type: AppToastType.warning,
                                            );
                                            return;
                                          }
                                          _emailController.text = email;
                                          Navigator.of(dialogContext).pop();
                                          context.read<AuthSessionBloc>().add(
                                            PasswordResetEmailRequested(
                                              email: email,
                                            ),
                                          );
                                        },
                                        child: const Text('Send link'),
                                      ),
                                    ],
                                  ),
                                );
                              },
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.darkGreen,
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 44),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const AuthLinkText(
                                text: 'Forgot password?',
                              ),
                            ),
                          ),
                          SizedBox(height: AppResponsive.value(context, 24)),
                          const Spacer(),
                          // Disabled while a request runs, so a double tap
                          // cannot submit twice.
                          BlocBuilder<AuthSessionBloc, AuthSessionState>(
                            buildWhen: (previous, current) =>
                                previous.status != current.status,
                            builder: (context, state) => AppActionButton(
                              label: 'Sign In',
                              onPressed:
                                  state.status == AuthSessionStatus.loading
                                  ? null
                                  : () => _signIn(context),
                            ),
                          ),
                          const AuthOrDivider(),
                          BlocBuilder<AuthSessionBloc, AuthSessionState>(
                            buildWhen: (previous, current) =>
                                previous.status != current.status,
                            builder: (context, state) => GoogleSignInButton(
                              onPressed:
                                  state.status == AuthSessionStatus.loading
                                  ? null
                                  : () => context.read<AuthSessionBloc>().add(
                                      const GoogleSignInRequested(),
                                    ),
                            ),
                          ),
                          AuthFooterLink(
                            prompt: 'New to NutriVision?',
                            action: 'Sign Up',
                            onPressed: () => context.push('/sign-up'),
                          ),
                          // Keeps the footer above the home indicator.
                          SizedBox(
                            height: math.max(
                              MediaQuery.paddingOf(context).bottom,
                              AppResponsive.value(context, 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
