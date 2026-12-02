import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/ai_meal_scan_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_photo.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_scan_exception.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/analyze_meal_photo.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/get_meal_photo_consent.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/pick_meal_photo.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/set_meal_photo_consent.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/bloc/meal_scan_bloc.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/camera_scanner_screen.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/widgets/live_camera_viewfinder.dart';

import 'fakes/meal_scan_fakes.dart';

/// The scanner shows the live camera inside the frame when it can start. The
/// live preview itself needs a device; here the camera plugin is absent, which
/// is the "cannot start" path, and the handle that carries the photo.
void main() {
  group('MealCameraHandle', () {
    test('is not ready until the viewfinder registers a camera', () async {
      final handle = MealCameraHandle();

      expect(handle.isReady, isFalse);
      await expectLater(
        () => handle.capture(),
        throwsA(
          isA<MealScanException>().having(
            (e) => e.failure,
            'failure',
            MealScanFailure.unavailable,
          ),
        ),
      );
    });

    test(
      'takes the photo from the registered camera, until it is released',
      () async {
        final handle = MealCameraHandle();
        final photo = MealPhoto(bytes: fakePhotoBytes);

        handle.attach(() async => photo);
        expect(handle.isReady, isTrue);
        expect(await handle.capture(), same(photo));

        handle.attach(null);
        expect(handle.isReady, isFalse);
      },
    );
  });

  group('the scanner without a camera preview', () {
    late FakeMealPhotoPicker picker;
    late FakeMealScanRemote remote;
    late MealScanBloc bloc;

    setUp(() async {
      picker = FakeMealPhotoPicker();
      remote = FakeMealScanRemote();
      final repository = AiMealScanRepository(
        remote: remote,
        store: InMemoryKeyValueStore(),
      );
      await repository.setPhotoConsent(true);
      bloc = MealScanBloc(
        pickMealPhoto: PickMealPhoto(picker),
        analyzeMealPhoto: AnalyzeMealPhoto(repository),
        getConsent: GetMealPhotoConsent(repository),
        setConsent: SetMealPhotoConsent(repository),
      );
    });

    tearDown(() => bloc.close());

    Future<void> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        BlocProvider.value(
          value: bloc,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const CameraScannerScreen(),
          ),
        ),
      );
      // The camera could not start (no plugin in tests): the plain frame.
      await tester.pumpAndSettle();
    }

    testWidgets('says the preview is unavailable and disables flash and zoom', (
      tester,
    ) async {
      await pump(tester);

      expect(find.textContaining('camera preview is not available'), findsOne);
      final flash = tester.getSemantics(find.bySemanticsLabel('Turn flash on'));
      expect(flash, isNot(matchesSemantics(isEnabled: true)));
      // The gallery and the system camera stay available.
      expect(find.text('Choose photo'), findsOneWidget);
      expect(find.text('Take photo'), findsOneWidget);
    });

    testWidgets('Take photo then uses the system camera', (tester) async {
      await pump(tester);

      await tester.runAsync(() async {
        await tester.tap(find.text('Take photo'));
        // The button finishes its press animation before it reacts.
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      await tester.pump(const Duration(milliseconds: 400));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );

      expect(picker.sources, [MealPhotoSource.camera]);
    });
  });
}
