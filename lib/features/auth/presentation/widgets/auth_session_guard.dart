import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/app_toast.dart';
import '../bloc/auth_session_bloc.dart';

/// App-wide protection of the signed-in area.
///
/// - When the session ends outside the app (account disabled or deleted,
///   session revoked), leaves any signed-in screen for Sign In and explains
///   why, wherever the user is.
/// - When the app returns to the foreground, asks [AuthSessionBloc] to
///   check the session with the server (the repository limits how often).
///
/// Placed in `MaterialApp.router`'s `builder`, above the navigator, so it
/// navigates and shows toasts through [router].
class AuthSessionGuard extends StatefulWidget {
  const AuthSessionGuard({
    super.key,
    required this.router,
    required this.child,
    this.publicPaths = defaultPublicPaths,
  });

  /// Routes that do not need a session; the guard does not navigate away
  /// from them.
  static const defaultPublicPaths = {
    '/splash',
    '/welcome',
    '/sign-in',
    '/sign-up',
  };

  final GoRouter router;
  final Widget child;
  final Set<String> publicPaths;

  @override
  State<AuthSessionGuard> createState() => _AuthSessionGuardState();
}

class _AuthSessionGuardState extends State<AuthSessionGuard>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<AuthSessionBloc>().add(
        const AuthSessionRevalidateRequested(),
      );
    }
  }

  /// Location of the screen on top of the stack, including screens opened
  /// with `push`/`pushNamed`. `currentConfiguration.uri` reflects only the
  /// base location, so onboarding pushed over `/sign-up` would read as
  /// public.
  static String? _topLocation(GoRouter router) {
    final configuration = router.routerDelegate.currentConfiguration;
    if (configuration.isEmpty) return null;
    return Uri.parse(configuration.last.matchedLocation).path;
  }

  void _onSessionEnded(AuthSessionState state) {
    final router = widget.router;
    final deleted = state.signOutReason == AuthSignOutReason.accountDeleted;
    final location = _topLocation(router);
    if (deleted) {
      // The account is gone: start again from the welcome screen.
      router.go('/welcome');
    } else if (location == null || !widget.publicPaths.contains(location)) {
      router.go('/sign-in');
    }
    // After the navigation settles, so the toast sits above the new page.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final overlay = router.routerDelegate.navigatorKey.currentState?.overlay;
      if (overlay == null) return;
      AppToast.showIn(
        overlay,
        message: state.message ?? AuthSessionBloc.sessionEndedMessage,
        type: deleted ? AppToastType.success : AppToastType.warning,
      );
    });
  }

  static bool _endedOutsideSignOut(AuthSessionState state) =>
      state.signOutReason == AuthSignOutReason.sessionEnded ||
      state.signOutReason == AuthSignOutReason.accountDeleted;

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthSessionBloc, AuthSessionState>(
      listenWhen: (previous, current) =>
          _endedOutsideSignOut(current) &&
          previous.signOutReason != current.signOutReason,
      listener: (context, state) => _onSessionEnded(state),
      child: widget.child,
    );
  }
}
