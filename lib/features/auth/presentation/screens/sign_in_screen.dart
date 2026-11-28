import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../../core/widgets/app_green_header.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_action_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/app_toast.dart';
import '../bloc/auth_session_bloc.dart';
import '../cubit/sign_in_cubit.dart';
import '../utils/auth_validation.dart';
import '../widgets/auth_underlined_text.dart';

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
            if (state.status == AuthSessionStatus.signedIn) {
              AppToast.show(
                context,
                message:
                    'Welcome back${state.user?.name == null ? '' : ', ${state.user!.name}'}!',
                type: AppToastType.success,
              );
              context.go('/splash?destination=home');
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
                type: AppToastType.success,
              );
            }
          },
          child: AppOverlayScaffold(
            header: AppGreenHeader(
              title: 'Good to see you again.',
              subtitle: 'Your food, your goals, your everyday balance.',
              eyebrow: 'YOUR ACCOUNT',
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
                AppResponsive.value(context, 18),
                0,
                AppResponsive.value(context, 18),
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
                            AppResponsive.standardHeaderHeight,
                          ) +
                          AppResponsive.value(context, 22),
                    ),
                    sliver: SliverFillRemaining(
                      hasScrollBody: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppTextField(
                            label: 'Email',
                            hintText: 'mohamed@example.com',
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            suffixIcon: const Icon(
                              Icons.mail_outline,
                              color: AppColors.green,
                              size: 17,
                            ),
                          ),
                          SizedBox(height: AppResponsive.value(context, 9)),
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
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () {
                                final emailCtrl = TextEditingController(
                                  text: _emailController.text.trim(),
                                );
                                final newPassCtrl = TextEditingController();
                                final confirmPassCtrl = TextEditingController();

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
                                        children: [
                                          AppTextField(
                                            label: 'Registered email',
                                            hintText: 'you@example.com',
                                            controller: emailCtrl,
                                            keyboardType:
                                                TextInputType.emailAddress,
                                          ),
                                          SizedBox(
                                            height: AppResponsive.value(
                                              dialogContext,
                                              10,
                                            ),
                                          ),
                                          AppTextField(
                                            label: 'New password',
                                            hintText: 'At least 8 characters',
                                            controller: newPassCtrl,
                                            obscureText: true,
                                          ),
                                          SizedBox(
                                            height: AppResponsive.value(
                                              dialogContext,
                                              10,
                                            ),
                                          ),
                                          AppTextField(
                                            label: 'Confirm password',
                                            hintText: 'Repeat password',
                                            controller: confirmPassCtrl,
                                            obscureText: true,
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
                                          final p1 = newPassCtrl.text;
                                          final p2 = confirmPassCtrl.text;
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
                                          if (!AuthValidation.isValidPassword(
                                            p1,
                                          )) {
                                            AppToast.show(
                                              dialogContext,
                                              message:
                                                  'Password must be at least 8 characters with letters and digits.',
                                              type: AppToastType.warning,
                                            );
                                            return;
                                          }
                                          if (p1 != p2) {
                                            AppToast.show(
                                              dialogContext,
                                              message:
                                                  'Passwords do not match.',
                                              type: AppToastType.warning,
                                            );
                                            return;
                                          }
                                          _emailController.text = email;
                                          Navigator.of(dialogContext).pop();
                                          context.read<AuthSessionBloc>().add(
                                            PasswordResetRequested(
                                              email: email,
                                              newPassword: p1,
                                            ),
                                          );
                                        },
                                        child: const Text('Update'),
                                      ),
                                    ],
                                  ),
                                );
                              },
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.darkGreen,
                                padding: EdgeInsets.zero,
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const AuthUnderlinedText(
                                text: 'Forgot password?',
                              ),
                            ),
                          ),
                          const Spacer(),
                          AppActionButton(
                            label: 'Sign In',
                            onPressed: () => _signIn(context),
                          ),
                          SizedBox(height: AppResponsive.value(context, 12)),
                          Center(
                            child: GestureDetector(
                              onTap: () => context.push('/sign-up'),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'New to NutriVision?',
                                    style: TextStyle(
                                      color: AppColors.darkGreen,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(width: 3),
                                  const AuthUnderlinedText(text: 'Sign Up'),
                                ],
                              ),
                            ),
                          ),
                          SizedBox(height: AppResponsive.value(context, 18)),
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
