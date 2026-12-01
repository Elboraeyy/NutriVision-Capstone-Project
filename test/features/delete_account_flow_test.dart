import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/app/router/app_router.dart';
import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/features/auth/data/repositories/in_memory_auth_repository.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/entities/reauth_method.dart';
import 'package:nutrivision_capstone_project/features/auth/presentation/bloc/auth_session_bloc.dart';
import 'package:nutrivision_capstone_project/features/profile/data/repositories/in_memory_profile_repository.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/usecases/clear_user_data.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/usecases/delete_account.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/usecases/export_user_data.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/usecases/get_profile_settings.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/usecases/save_profile_settings.dart';
import 'package:nutrivision_capstone_project/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:nutrivision_capstone_project/features/profile/presentation/screens/privacy_data_screen.dart';
import 'package:nutrivision_capstone_project/features/welcome/presentation/screens/welcome_screen.dart';
import 'package:nutrivision_capstone_project/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/account_data_remote_fake.dart';

/// Phase 7 part B of docs/user-data-architecture.md: deleting the account
/// from Privacy & data management.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('ProfileBloc account deletion', () {
    late InMemoryAuthRepository auth;
    late FakeAccountDataRemote remote;
    late InMemoryProfileRepository repository;
    late ProfileBloc bloc;

    setUp(() async {
      auth = InMemoryAuthRepository();
      remote = FakeAccountDataRemote();
      repository = InMemoryProfileRepository(
        store: InMemoryKeyValueStore(),
        authRepository: auth,
        accountDataRemote: remote,
      );
      bloc = ProfileBloc(
        getSettings: GetProfileSettings(repository),
        saveSettings: SaveProfileSettings(repository),
        exportUserData: ExportUserData(repository),
        clearUserData: ClearUserData(repository),
        deleteAccount: DeleteAccount(
          authRepository: auth,
          profileRepository: repository,
        ),
        repository: repository,
      );
      await auth.signUp(
        name: 'Maya',
        email: 'maya@test.com',
        password: 'Password1',
      );
    });

    tearDown(() async {
      await bloc.close();
      repository.dispose();
    });

    Future<ProfileState> deletion({String? password}) async {
      bloc.add(ProfileAccountDeletionRequested(password: password));
      return bloc.stream.firstWhere((s) => !s.isDeletingAccount);
    }

    test('offers password confirmation for a password account', () {
      expect(bloc.reauthMethod, ReauthMethod.password);
    });

    test('deletes the data and the account', () async {
      final state = await deletion(password: 'Password1');

      expect(state.errorMessage, isNull);
      expect(remote.deleted, ['maya@test.com']);
      expect(auth.currentUser, isNull);
    });

    test('a wrong password deletes nothing and says so', () async {
      final state = await deletion(password: 'wrong');

      expect(state.errorMessage, contains('Incorrect password'));
      expect(remote.deleted, isEmpty);
      expect(auth.currentUser, isNotNull);
    });

    test('offline keeps the account and reports it', () async {
      remote.failDeletes = true;

      final state = await deletion(password: 'Password1');

      expect(state.errorMessage, ProfileBloc.accountDeletionFailedMessage);
      expect(auth.currentUser, isNotNull);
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

    Future<InMemoryAuthRepository> openPrivacy(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final auth = InMemoryAuthRepository();
      await tester.runAsync(
        () => auth.signUp(
          name: 'Maya',
          email: 'maya@test.com',
          password: 'Password1',
        ),
      );
      AppRouter.router.go('/profile/privacy');
      await tester.pumpWidget(NutriVisionApp(authRepository: auth));
      await settle(tester);
      // The signed-in session, as after Splash restores it.
      tester
          .element(find.byType(PrivacyDataScreen))
          .read<AuthSessionBloc>()
          .add(const AuthSessionRestoreRequested());
      await settle(tester);
      return auth;
    }

    Future<void> confirmAndEnterPassword(
      WidgetTester tester,
      String password,
    ) async {
      final row = find.text('Delete account').first;
      await tester.ensureVisible(row);
      await tester.pump();
      await tester.tap(row);
      await tester.pump();
      expect(find.text('Confirm account deletion'), findsOneWidget);

      final acknowledge = find.text(
        'I understand this is permanent and irreversible',
      );
      await tester.ensureVisible(acknowledge);
      await tester.pump();
      await tester.tap(acknowledge);
      await tester.pump();

      final delete = find.widgetWithText(OutlinedButton, 'Delete account');
      await tester.ensureVisible(delete);
      await tester.pump();
      await tester.tap(delete);
      await tester.pumpAndSettle();

      expect(find.text('Confirm it’s you'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, password);
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete account'));
      await settle(tester);
    }

    testWidgets('the account section sits below clearing logs', (tester) async {
      await openPrivacy(tester);

      final logs = tester.getTopLeft(find.text('Clear food & water logs'));
      final account = tester.getTopLeft(find.text('Delete account').first);
      expect(account.dy, greaterThan(logs.dy));
      expect(tester.takeException(), isNull);
    });

    testWidgets('deleting the account ends on Welcome with a confirmation', (
      tester,
    ) async {
      final auth = await openPrivacy(tester);

      await confirmAndEnterPassword(tester, 'Password1');

      expect(auth.currentUser, isNull);
      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(find.text(AuthSessionBloc.accountDeletedMessage), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
    });

    testWidgets('a wrong password keeps the account and explains why', (
      tester,
    ) async {
      final auth = await openPrivacy(tester);

      await confirmAndEnterPassword(tester, 'wrong');

      expect(auth.currentUser, isNotNull);
      expect(find.byType(PrivacyDataScreen), findsOneWidget);
      expect(
        find.text('Incorrect password. Your account was not deleted.'),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 4));
    });
  });
}
