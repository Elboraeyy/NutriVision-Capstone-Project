import 'package:flutter/material.dart';
import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/theme/app_system_ui.dart';
import '../../../auth/presentation/bloc/auth_session_bloc.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    this.displayDuration = const Duration(milliseconds: 1200),
    this.destination,
    this.failsafeDelay,
  });

  /// Extra time the failsafe allows after [displayDuration]. It covers the
  /// auth repository's 10-second session restore timeout with a margin, so
  /// a slow restore is waited for instead of being treated as signed out.
  static const defaultFailsafeGrace = Duration(seconds: 12);

  final Duration displayDuration;
  final String? destination;

  /// When the splash stops waiting and navigates with what it knows.
  /// Defaults to [displayDuration] plus [defaultFailsafeGrace].
  final Duration? failsafeDelay;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  Timer? _timer;
  Timer? _failsafeTimer;
  late final AnimationController _animationController;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;
  late final Animation<Offset> _slideAnimation;
  bool _minimumDurationElapsed = false;
  bool _sessionResolved = false;
  bool _hasNavigated = false;
  AuthSessionState? _resolvedState;

  // Onboarding status of the signed-in account, resolved separately from
  // the session so a signed-in user is never sent Home without a profile.
  bool _onboardingResolved = false;
  bool _onboardingComplete = false;
  bool _onboardingRequested = false;
  StreamSubscription<OnboardingState>? _onboardingSub;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    );
    final curvedAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    );
    _fadeAnimation = Tween<double>(begin: 0, end: 1).animate(curvedAnimation);
    _scaleAnimation = Tween<double>(begin: .82, end: 1).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutBack),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, .12),
      end: Offset.zero,
    ).animate(curvedAnimation);
    _animationController.forward();
    _timer = Timer(widget.displayDuration, () {
      _minimumDurationElapsed = true;
      _maybeOpenNextRoute();
    });
    // Failsafe guarantee so SplashScreen can never stall indefinitely if storage
    // or async session restoration takes too long. The normal path navigates
    // as soon as the session and onboarding status are known.
    _failsafeTimer = Timer(
      widget.failsafeDelay ??
          widget.displayDuration + SplashScreen.defaultFailsafeGrace,
      _onFailsafe,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bloc = context.read<AuthSessionBloc>();
      if (widget.destination == 'home' ||
          bloc.state.status == AuthSessionStatus.signedIn) {
        _onSessionResolved(bloc.state);
        return;
      }
      bloc.add(const AuthSessionRestoreRequested());
    });
  }

  /// Navigates with the best information available when waiting took too
  /// long.
  void _onFailsafe() {
    if (!mounted || _hasNavigated) return;
    final session = context.read<AuthSessionBloc>().state;
    // A restore still running with a known user is treated as signed in.
    _resolvedState ??=
        session.status == AuthSessionStatus.loading && session.user != null
        ? session.copyWith(status: AuthSessionStatus.signedIn)
        : session;
    _minimumDurationElapsed = true;
    _sessionResolved = true;
    if (!_onboardingResolved) {
      // Status check did not answer in time: use the profile already
      // loaded. When nothing is known it reads as not completed, so
      // onboarding resumes rather than Home opening without a profile.
      _onboardingResolved = true;
      _onboardingComplete = _knownOnboardingComplete();
    }
    _maybeOpenNextRoute();
  }

  bool _knownOnboardingComplete() {
    try {
      return context.read<OnboardingBloc>().state.profile.isCompleted;
    } on ProviderNotFoundException {
      return false;
    }
  }

  void _onSessionResolved(AuthSessionState state) {
    _resolvedState = state;
    _sessionResolved = true;
    if (state.status == AuthSessionStatus.signedIn &&
        widget.destination != 'home') {
      _requestOnboardingStatus();
    }
    _maybeOpenNextRoute();
  }

  /// Asks [OnboardingBloc] to load the signed-in account's onboarding
  /// profile; the next status check tells whether it was completed.
  void _requestOnboardingStatus() {
    if (_onboardingRequested) return;
    _onboardingRequested = true;
    final OnboardingBloc onboarding;
    try {
      onboarding = context.read<OnboardingBloc>();
    } on ProviderNotFoundException {
      // No onboarding state above Splash (isolated tests): nothing to check.
      _onboardingResolved = true;
      _onboardingComplete = true;
      return;
    }
    final baseline = onboarding.state.statusChecks;
    _onboardingSub = onboarding.stream.listen((state) {
      if (state.statusChecks <= baseline) return;
      _onboardingSub?.cancel();
      _onboardingResolved = true;
      _onboardingComplete = state.profile.isCompleted;
      _maybeOpenNextRoute();
    });
    onboarding.add(const OnboardingStatusRequested());
  }

  void _maybeOpenNextRoute() {
    if (!mounted ||
        _hasNavigated ||
        !_minimumDurationElapsed ||
        !_sessionResolved) {
      return;
    }

    final resolved = _resolvedState;
    // Explicit Home (after finishing onboarding).
    if (widget.destination == 'home') {
      _hasNavigated = true;
      context.go('/home');
      return;
    }

    if (resolved?.status == AuthSessionStatus.signedIn) {
      if (!_onboardingResolved) {
        _requestOnboardingStatus();
        return;
      }
      _hasNavigated = true;
      // Returning users who finished onboarding go Home; anyone else
      // (new device, interrupted onboarding) resumes it.
      context.go(_onboardingComplete ? '/home' : '/onboarding/goal');
      return;
    }

    _hasNavigated = true;
    if (resolved != null && !resolved.hasSeenWelcome) {
      context.read<AuthSessionBloc>().add(const WelcomeSeenMarked());
      context.go('/welcome');
    } else {
      context.go('/sign-in');
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _failsafeTimer?.cancel();
    _onboardingSub?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scale = AppResponsive.scale(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.greenScreen,
      child: BlocListener<AuthSessionBloc, AuthSessionState>(
        listener: (context, state) {
          if (state.status == AuthSessionStatus.signedIn ||
              state.status == AuthSessionStatus.signedOut ||
              state.status == AuthSessionStatus.failure) {
            _onSessionResolved(state);
          }
        },
        child: Scaffold(
          backgroundColor: AppColors.green,
          body: ColoredBox(
            color: AppColors.green,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Center(
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: SlideTransition(
                      position: _slideAnimation,
                      child: ScaleTransition(
                        scale: _scaleAnimation,
                        child: SvgPicture.asset(
                          AppAssets.logo,
                          width: 213 * scale,
                          height: 168 * scale,
                          fit: BoxFit.contain,
                          semanticsLabel: 'NutriVision',
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
