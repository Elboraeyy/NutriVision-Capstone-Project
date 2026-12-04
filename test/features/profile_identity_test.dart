import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/core/storage/account_local_data.dart';
import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/core/widgets/app_avatar.dart';
import 'package:nutrivision_capstone_project/features/auth/data/repositories/in_memory_auth_repository.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/usecases/sign_in.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/usecases/sign_out.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/usecases/sign_up.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/usecases/update_display_name.dart';
import 'package:nutrivision_capstone_project/features/auth/presentation/bloc/auth_session_bloc.dart';
import 'package:nutrivision_capstone_project/features/profile/data/repositories/local_profile_photo_repository.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/repositories/profile_photo_repository.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/usecases/manage_profile_photo.dart';
import 'package:nutrivision_capstone_project/features/profile/presentation/bloc/profile_identity_bloc.dart';
import 'package:nutrivision_capstone_project/features/profile/presentation/screens/edit_profile_screen.dart';

// Owner request, 2026-12-04: a Profile section to add a photo and change the
// name. The photo stays on the device. Plan: agents/tests/features/profile.md.

/// A 1×1 PNG, enough to decode as an image.
final _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0xF8, 0xCF, 0xC0, 0xF0,
  0x1F, 0x00, 0x05, 0x00, 0x01, 0xFF, 0x89, 0x99, 0x3D, 0x1D, 0x00, 0x00,
  0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

class _Picker implements ProfilePhotoPicker {
  Uint8List? next;
  ProfilePhotoFailure? failure;
  final sources = <ProfilePhotoSource>[];

  @override
  Future<Uint8List?> pick(ProfilePhotoSource source) async {
    sources.add(source);
    final error = failure;
    if (error != null) throw ProfilePhotoException(error);
    return next;
  }
}

class _Harness {
  _Harness._(
    this.auth,
    this.store,
    this.picker,
    this.photos,
    this.session,
    this.identity,
  );

  static Future<_Harness> create() async {
    final auth = InMemoryAuthRepository();
    await auth.signUp(
      name: 'Maya Adel',
      email: 'maya@example.com',
      password: 'Password1',
    );
    final store = InMemoryKeyValueStore();
    final picker = _Picker();
    final photos = LocalProfilePhotoRepository(
      store: store,
      authRepository: auth,
      picker: picker,
    );
    final session = AuthSessionBloc(
      repository: auth,
      signIn: SignIn(auth),
      signUp: SignUp(auth),
      signOut: SignOut(auth),
    );
    final identity = ProfileIdentityBloc(
      getPhoto: GetProfilePhoto(photos),
      choosePhoto: ChooseProfilePhoto(photos),
      removePhoto: RemoveProfilePhoto(photos),
      updateName: UpdateDisplayName(auth),
      photoChanges: photos.changes,
    )..add(const ProfileIdentityStarted());
    return _Harness._(auth, store, picker, photos, session, identity);
  }

  final InMemoryAuthRepository auth;
  final InMemoryKeyValueStore store;
  final _Picker picker;
  final LocalProfilePhotoRepository photos;
  final AuthSessionBloc session;
  final ProfileIdentityBloc identity;

  Future<void> close() async {
    await identity.close();
    await session.close();
    photos.dispose();
  }
}

void main() {
  group('profile photo', () {
    test('a chosen photo is kept, shown, and can be removed', () async {
      final h = await _Harness.create();
      addTearDown(h.close);
      h.picker.next = _png;

      h.identity.add(const ProfilePhotoChosen(ProfilePhotoSource.gallery));
      await pumpEventQueue();

      expect(h.identity.state.photo, _png);
      expect(
        h.identity.state.feedback?.message,
        ProfileIdentityBloc.photoSavedMessage,
      );
      expect(await h.photos.getPhoto(), _png);

      h.identity.add(const ProfilePhotoRemoved());
      await pumpEventQueue();
      expect(h.identity.state.photo, isNull);
      expect(await h.photos.getPhoto(), isNull);
    });

    test('cancelling changes nothing and says nothing', () async {
      final h = await _Harness.create();
      addTearDown(h.close);

      h.identity.add(const ProfilePhotoChosen(ProfilePhotoSource.camera));
      await pumpEventQueue();

      expect(h.picker.sources, [ProfilePhotoSource.camera]);
      expect(h.identity.state.photo, isNull);
      expect(h.identity.state.feedback, isNull);
      expect(h.identity.state.photoBusy, isFalse);
    });

    test('a denied camera explains how to allow it', () async {
      final h = await _Harness.create();
      addTearDown(h.close);
      h.picker.failure = ProfilePhotoFailure.permissionDenied;

      h.identity.add(const ProfilePhotoChosen(ProfilePhotoSource.camera));
      await pumpEventQueue();

      expect(h.identity.state.feedback?.isError, isTrue);
      expect(h.identity.state.feedback?.message, contains('Settings'));
    });

    test('each account has its own photo, removed with its data', () async {
      final h = await _Harness.create();
      addTearDown(h.close);
      h.picker.next = _png;
      h.identity.add(const ProfilePhotoChosen(ProfilePhotoSource.gallery));
      await pumpEventQueue();
      final uid = h.auth.currentScopeId;

      final keys = await h.store.getKeys();
      expect(keys.where((k) => AccountLocalData.belongsTo(k, uid)), isNotEmpty);

      await h.auth.signOut();
      await h.auth.signIn(email: 'other@example.com', password: 'Password1');
      await pumpEventQueue();
      expect(h.identity.state.photo, isNull);

      await AccountLocalData.remove(h.store, uid);
      await h.auth.signOut();
      await h.auth.signIn(email: 'maya@example.com', password: 'Password1');
      expect(await h.photos.getPhoto(), isNull);
    });
  });

  group('name', () {
    test('a new name reaches the account and the session', () async {
      final h = await _Harness.create();
      addTearDown(h.close);

      h.identity.add(const ProfileNameSaved('  Maya   Hassan '));
      await pumpEventQueue();

      expect(h.auth.currentUser?.name, 'Maya Hassan');
      expect(h.session.state.user?.name, 'Maya Hassan');
      expect(
        h.identity.state.feedback?.message,
        ProfileIdentityBloc.nameSavedMessage,
      );
    });

    test('an empty or too long name is refused with a reason', () async {
      final h = await _Harness.create();
      addTearDown(h.close);

      h.identity.add(const ProfileNameSaved('   '));
      await pumpEventQueue();
      expect(
        h.identity.state.feedback?.message,
        UpdateDisplayName.emptyMessage,
      );

      h.identity.add(ProfileNameSaved('a' * 101));
      await pumpEventQueue();
      expect(
        h.identity.state.feedback?.message,
        UpdateDisplayName.tooLongMessage,
      );
      expect(h.auth.currentUser?.name, 'Maya Adel');
    });
  });

  group('Edit profile screen', () {
    Future<_Harness> pump(WidgetTester tester) async {
      final h = await tester.runAsync(_Harness.create);
      addTearDown(() => tester.runAsync(h!.close));
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: h!.session),
            BlocProvider.value(value: h.identity),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const EditProfileScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      return h;
    }

    testWidgets('saving a new name updates it and confirms', (tester) async {
      final h = await pump(tester);
      expect(find.text('Edit profile'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Maya Adel'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Maya Hassan');
      await tester.pump();
      await tester.tap(find.text('Save name'));
      await tester.runAsync(pumpEventQueue);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(h.auth.currentUser?.name, 'Maya Hassan');
      expect(find.text(ProfileIdentityBloc.nameSavedMessage), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('the avatar offers camera and photos, and remove once set', (
      tester,
    ) async {
      final h = await pump(tester);
      final handle = tester.ensureSemantics();

      await tester.tap(find.bySemanticsLabel('Add a profile photo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Take a photo'), findsOneWidget);
      expect(find.text('Choose from photos'), findsOneWidget);
      expect(find.text('Remove photo'), findsNothing);

      h.picker.next = _png;
      await tester.tap(find.text('Choose from photos'));
      await tester.pump();
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(pumpEventQueue);
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(h.picker.sources, [ProfilePhotoSource.gallery]);
      expect(h.identity.state.photo, _png);
      expect(tester.widget<AppAvatar>(find.byType(AppAvatar)).photo, _png);

      await tester.tap(find.bySemanticsLabel('Change profile photo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Remove photo'), findsOneWidget);
      handle.dispose();
      await tester.pump(const Duration(seconds: 5));
    });
  });
}
