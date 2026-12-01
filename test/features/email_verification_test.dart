import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/app/router/app_router.dart';
import 'package:nutrivision_capstone_project/features/auth/data/repositories/in_memory_auth_repository.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/entities/auth_exception.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/usecases/check_email_verification.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/usecases/send_email_verification.dart';
import 'package:nutrivision_capstone_project/features/auth/presentation/bloc/auth_session_bloc.dart';
import 'package:nutrivision_capstone_project/features/auth/presentation/bloc/email_verification_bloc.dart';
import 'package:nutrivision_capstone_project/features/profile/presentation/screens/privacy_data_screen.dart';
import 'package:nutrivision_capstone_project/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Soft email verification: password accounts get a verification email and
/// a "Verify your email" card in Privacy & data management; the app stays
/// usable.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('EmailVerificationBloc', () {
    late _VerificationAuth auth;
    late EmailVerificationBloc bloc;

    setUp(() async {
      auth = _VerificationAuth();
      await auth.signIn(email: 'maya@test.com', password: 'Password1');
      bloc = EmailVerificationBloc(
        repository: auth,
        sendEmailVerification: SendEmailVerification(auth),
        checkEmailVerification: CheckEmailVerification(auth),
      );
    });

    tearDown(() => bloc.close());

    Future<EmailVerificationState> after(EmailVerificationEvent event) async {
      bloc.add(event);
      await _settle();
      return bloc.state;
    }

    test('starts with the account\'s status and email', () async {
      final state = await after(const EmailVerificationStarted());

      expect(state.needsVerification, isTrue);
      expect(state.email, 'maya@test.com');
      expect(state.feedback, isNull);
    });

    test('resending reports success, or the error message', () async {
      await after(const EmailVerificationStarted());

      var state = await after(const EmailVerificationResendRequested());
      expect(auth.sent, 1);
      expect(state.feedback, EmailVerificationFeedback.sent);
      expect(state.isSending, isFalse);

      auth.sendError = const AuthException(
        'Too many attempts. Please wait a moment and try again.',
        code: AuthErrorCode.tooManyRequests,
      );
      state = await after(const EmailVerificationResendRequested());
      expect(state.feedback, EmailVerificationFeedback.sendFailed);
      expect(state.feedbackMessage, contains('Too many attempts'));
    });

    test('checking before and after the link is opened', () async {
      await after(const EmailVerificationStarted());

      var state = await after(const EmailVerificationCheckRequested());
      expect(state.feedback, EmailVerificationFeedback.stillUnverified);
      expect(state.needsVerification, isTrue);

      auth.verifiedOnServer = true;
      state = await after(const EmailVerificationCheckRequested());
      expect(state.feedback, EmailVerificationFeedback.verified);
      expect(state.needsVerification, isFalse);
    });

    test('signing out clears the status', () async {
      await after(const EmailVerificationStarted());

      await auth.signOut();
      await _settle();

      expect(bloc.state.needsVerification, isFalse);
      expect(bloc.state.email, isEmpty);
    });
  });

  group('Privacy & data management', () {
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));
      }
    }

    Future<void> openPrivacy(
      WidgetTester tester,
      InMemoryAuthRepository auth,
    ) async {
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.runAsync(
        () => auth.signIn(email: 'maya@test.com', password: 'Password1'),
      );
      AppRouter.router.go('/profile/privacy');
      await tester.pumpWidget(NutriVisionApp(authRepository: auth));
      await settle(tester);
      tester
          .element(find.byType(PrivacyDataScreen))
          .read<AuthSessionBloc>()
          .add(const AuthSessionRestoreRequested());
      await settle(tester);
    }

    testWidgets('an unverified email shows the card; verifying hides it', (
      tester,
    ) async {
      final auth = _VerificationAuth();
      await openPrivacy(tester, auth);

      expect(find.text('Verify your email'), findsOneWidget);
      expect(find.textContaining('maya@test.com'), findsOneWidget);

      auth.verifiedOnServer = true;
      final check = find.text("I've verified");
      await _centre(tester, check);
      await tester.pump();
      await tester.tap(check);
      await settle(tester);

      expect(find.text('Your email is verified.'), findsOneWidget);
      expect(find.text('Verify your email'), findsNothing);
    });

    testWidgets('resend shows a confirmation', (tester) async {
      final auth = _VerificationAuth();
      await openPrivacy(tester, auth);

      final resend = find.text('Resend email');
      await _centre(tester, resend);
      await tester.pump();
      await tester.tap(resend);
      await settle(tester);

      expect(auth.sent, 1);
      expect(
        find.text('Verification email sent to maya@test.com.'),
        findsOneWidget,
      );
    });

    testWidgets('a verified account sees no card', (tester) async {
      await openPrivacy(tester, InMemoryAuthRepository());

      expect(find.text('Verify your email'), findsNothing);
    });
  });
}

Future<void> _settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// A password account whose email is not verified until [verifiedOnServer]
/// is set and the app checks again.
class _VerificationAuth extends InMemoryAuthRepository {
  bool _needs = true;
  bool verifiedOnServer = false;
  int sent = 0;
  AuthException? sendError;

  @override
  bool get emailNeedsVerification => currentUser != null && _needs;

  @override
  Future<void> sendEmailVerification() async {
    final error = sendError;
    if (error != null) throw error;
    sent++;
  }

  @override
  Future<bool> refreshEmailVerification() async {
    if (verifiedOnServer) _needs = false;
    return emailNeedsVerification;
  }
}

/// Scrolls [finder] to the middle of the screen, clear of the overlaid
/// header and floating navigation.
Future<void> _centre(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(tester.element(finder), alignment: .5);
  await tester.pump();
}
