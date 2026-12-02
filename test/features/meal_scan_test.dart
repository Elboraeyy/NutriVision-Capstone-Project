import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/features/meals/data/datasources/meal_scan_remote_data_source.dart';
import 'package:nutrivision_capstone_project/features/meals/data/models/scanned_meal_mapper.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/ai_meal_scan_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_photo.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_scan_exception.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/scanned_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/analyze_meal_photo.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/get_meal_photo_consent.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/pick_meal_photo.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/set_meal_photo_consent.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/bloc/meal_scan_bloc.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/bloc/meals_bloc.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/delete_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/get_recent_meals.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/save_meal.dart';

import 'fakes/meal_scan_fakes.dart';

/// Photo scan: the photo goes to the AI service once the user allowed it, and
/// the estimate becomes a draft to review. Nothing is saved or trusted
/// blindly.
void main() {
  group('ScannedMealMapper', () {
    test('turns a valid answer into a meal', () {
      final meal = ScannedMealMapper.fromJson(chickenBowlScan())!;

      expect(meal.name, 'Chicken and rice bowl');
      expect(meal.confidence, ScanConfidence.medium);
      expect(meal.note, 'Portion sizes are guessed.');
      expect(meal.items.map((i) => i.name), [
        'Grilled chicken',
        'White rice',
        'Mozzarella',
      ]);
      expect(meal.items.first.grams, 120);
    });

    test('calories that disagree with the macros are recomputed', () {
      final meal = ScannedMealMapper.fromJson({
        'name': 'Pasta',
        'items': [
          // 10 g protein + 60 g carbs + 5 g fat = 325 kcal, not 50.
          {
            'name': 'Pasta',
            'grams': 200,
            'calories': 50,
            'protein': 10,
            'carbs': 60,
            'fat': 5,
          },
          // Close enough: kept as given.
          {
            'name': 'Egg',
            'grams': 50,
            'calories': 80,
            'protein': 6,
            'carbs': 1,
            'fat': 5,
          },
        ],
      })!;

      expect(meal.items[0].calories, closeTo(325, 0.01));
      expect(meal.items[1].calories, 80);
    });

    test('drops items with missing or impossible values', () {
      final meal = ScannedMealMapper.fromJson({
        'name': 'Plate',
        'items': [
          {
            'name': 'Rice',
            'grams': 100,
            'calories': 130,
            'protein': 3,
            'carbs': 28,
            'fat': 0,
          },
          {
            'name': 'No weight',
            'calories': 100,
            'protein': 1,
            'carbs': 1,
            'fat': 1,
          },
          {
            'name': 'Huge',
            'grams': 100000,
            'calories': 1,
            'protein': 1,
            'carbs': 1,
            'fat': 1,
          },
          {
            'name': '',
            'grams': 10,
            'calories': 1,
            'protein': 1,
            'carbs': 1,
            'fat': 1,
          },
          'not an item',
        ],
      })!;

      expect(meal.items.map((i) => i.name), ['Rice']);
    });

    test('is null when no usable food is left', () {
      expect(ScannedMealMapper.fromJson({'items': <Object>[]}), isNull);
      expect(ScannedMealMapper.fromJson({'name': 'x'}), isNull);
    });

    test('links and control characters are removed from text', () {
      final meal = ScannedMealMapper.fromJson({
        'name': 'Salad see https://evil.example now',
        'note': 'Visit http://x.y\u0000 today',
        'items': [
          {
            'name': 'Lettuce\u0000',
            'grams': 50,
            'calories': 8,
            'protein': 1,
            'carbs': 1,
            'fat': 0,
          },
        ],
      })!;

      expect(meal.name, isNot(contains('http')));
      expect(meal.note, isNot(contains('http')));
      expect(meal.items.single.name, 'Lettuce');
    });

    test('keeps at most 12 foods; an unknown confidence is low', () {
      final meal = ScannedMealMapper.fromJson({
        'name': 'Buffet',
        'confidence': 'certain',
        'items': [
          for (var i = 0; i < 20; i++)
            {
              'name': 'Food $i',
              'grams': 10,
              'calories': 20,
              'protein': 1,
              'carbs': 3,
              'fat': 0.5,
            },
        ],
      })!;

      expect(meal.items, hasLength(12));
      expect(meal.confidence, ScanConfidence.low);
    });
  });

  group('AiMealScanRepository', () {
    late InMemoryKeyValueStore store;
    late FakeMealScanRemote remote;
    late AiMealScanRepository repository;

    setUp(() {
      store = InMemoryKeyValueStore();
      remote = FakeMealScanRemote();
      repository = AiMealScanRepository(remote: remote, store: store);
    });

    test(
      'the consent is asked until answered, then remembered on the device',
      () async {
        expect(await repository.photoConsent(), isNull);

        await repository.setPhotoConsent(true);
        expect(await repository.photoConsent(), isTrue);
        expect(
          await AiMealScanRepository(store: store).photoConsent(),
          isTrue,
          reason: 'a new instance reads the same device storage',
        );

        await repository.setPhotoConsent(false);
        expect(await repository.photoConsent(), isFalse);
      },
    );

    test(
      'sends the photo as base64 with its type and returns the meal',
      () async {
        final photo = MealPhoto(bytes: fakePhotoBytes, mimeType: 'image/png');

        final meal = await repository.analyze(photo);

        expect(meal.name, 'Chicken and rice bowl');
        expect(remote.requests, hasLength(1));
        expect(remote.requests.single.mimeType, 'image/png');
        expect(base64Decode(remote.requests.single.base64Data), fakePhotoBytes);
      },
    );

    test(
      'an empty or oversized photo is refused without calling the service',
      () async {
        await expectLater(
          repository.analyze(MealPhoto(bytes: Uint8List(0))),
          throwsA(_failure(MealScanFailure.unreadable)),
        );
        await expectLater(
          repository.analyze(
            MealPhoto(bytes: Uint8List(AiMealScanRepository.maxPhotoBytes + 1)),
          ),
          throwsA(_failure(MealScanFailure.unreadable)),
        );
        expect(remote.requests, isEmpty);
      },
    );

    test('service failures keep their reason', () async {
      remote.error = const MealScanException(MealScanFailure.notFood);
      await expectLater(
        repository.analyze(MealPhoto(bytes: fakePhotoBytes)),
        throwsA(_failure(MealScanFailure.notFood)),
      );

      remote.error = const MealScanException(MealScanFailure.quota);
      await expectLater(
        repository.analyze(MealPhoto(bytes: fakePhotoBytes)),
        throwsA(_failure(MealScanFailure.quota)),
      );
    });

    test(
      'no service, an unusable answer, or a hang is "unavailable"',
      () async {
        await expectLater(
          AiMealScanRepository().analyze(MealPhoto(bytes: fakePhotoBytes)),
          throwsA(_failure(MealScanFailure.unavailable)),
        );

        remote.reply = {'items': <Object>[]};
        await expectLater(
          repository.analyze(MealPhoto(bytes: fakePhotoBytes)),
          throwsA(_failure(MealScanFailure.unavailable)),
        );

        remote
          ..reply = chickenBowlScan()
          ..gate = Completer<void>();
        final slow = AiMealScanRepository(
          remote: remote,
          timeout: const Duration(milliseconds: 30),
        );
        await expectLater(
          slow.analyze(MealPhoto(bytes: fakePhotoBytes)),
          throwsA(_failure(MealScanFailure.unavailable)),
        );
      },
    );
  });

  group('SupabaseMealScanRemoteDataSource', () {
    Future<void> expectFailure(
      FunctionException error,
      MealScanFailure failure,
    ) {
      final source = SupabaseMealScanRemoteDataSource(
        _ThrowingFunctions(error),
        () async => 'token',
      );
      return expectLater(
        source.scan(mimeType: 'image/jpeg', base64Data: 'abc'),
        throwsA(_failure(failure)),
      );
    }

    // The proxy answered 422 no_items when Gemini named no usable food; the
    // app used to call that an outage ("unavailable").
    test('a photo with no usable food asks for another photo', () async {
      await expectFailure(
        const FunctionException(status: 422, details: {'error': 'no_items'}),
        MealScanFailure.unreadable,
      );
    });

    test('other statuses keep their meaning', () async {
      await expectFailure(
        const FunctionException(status: 422, details: {'error': 'not_food'}),
        MealScanFailure.notFood,
      );
      await expectFailure(
        const FunctionException(status: 429, details: {'error': 'quota'}),
        MealScanFailure.quota,
      );
      await expectFailure(
        const FunctionException(status: 502, details: {'error': 'bad_reply'}),
        MealScanFailure.unavailable,
      );
    });
  });

  group('MealScanBloc', () {
    late FakeMealPhotoPicker picker;
    late FakeMealScanRemote remote;
    late AiMealScanRepository repository;
    late MealScanBloc bloc;

    setUp(() {
      picker = FakeMealPhotoPicker();
      remote = FakeMealScanRemote();
      repository = AiMealScanRepository(
        remote: remote,
        store: InMemoryKeyValueStore(),
      );
      bloc = MealScanBloc(
        pickMealPhoto: PickMealPhoto(picker),
        analyzeMealPhoto: AnalyzeMealPhoto(repository),
        getConsent: GetMealPhotoConsent(repository),
        setConsent: SetMealPhotoConsent(repository),
      );
    });

    tearDown(() => bloc.close());

    Future<MealScanState> settle() async {
      for (var i = 0; i < 30; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      return bloc.state;
    }

    test(
      'the first scan asks for permission before picking or sending anything',
      () async {
        bloc.add(const MealScanRequested(MealPhotoSource.camera));
        final state = await settle();

        expect(state.status, MealScanStatus.needsConsent);
        expect(state.pendingSource, MealPhotoSource.camera);
        expect(picker.sources, isEmpty);
        expect(remote.requests, isEmpty);
      },
    );

    test('a photo from the live camera waits for permission, then is analyzed '
        'without opening the system camera', () async {
      final photo = MealPhoto(bytes: fakePhotoBytes);
      bloc.add(MealScanPhotoProvided(photo));
      var state = await settle();

      expect(state.status, MealScanStatus.needsConsent);
      expect(state.pendingPhoto, same(photo));
      expect(remote.requests, isEmpty);

      bloc.add(const MealScanConsentAnswered(allowed: true));
      state = await settle();

      expect(state.status, MealScanStatus.done);
      expect(state.photo, same(photo));
      expect(remote.requests, hasLength(1));
      expect(picker.sources, isEmpty);
    });

    test('declining keeps the live-camera photo from being sent', () async {
      bloc
        ..add(MealScanPhotoProvided(MealPhoto(bytes: fakePhotoBytes)))
        ..add(const MealScanConsentAnswered(allowed: false));

      expect((await settle()).status, MealScanStatus.idle);
      expect(remote.requests, isEmpty);
    });

    test('with permission a live-camera photo is analyzed at once', () async {
      await repository.setPhotoConsent(true);

      bloc.add(MealScanPhotoProvided(MealPhoto(bytes: fakePhotoBytes)));
      final state = await settle();

      expect(state.status, MealScanStatus.done);
      expect(state.scanned!.name, 'Chicken and rice bowl');
      expect(picker.sources, isEmpty);
    });

    test('a failed analysis of a live-camera photo is reported', () async {
      await repository.setPhotoConsent(true);
      remote.error = const MealScanException(MealScanFailure.notFood);

      bloc.add(MealScanPhotoProvided(MealPhoto(bytes: fakePhotoBytes)));
      final state = await settle();

      expect(state.status, MealScanStatus.failure);
      expect(state.failure, MealScanFailure.notFood);
    });

    test(
      'allowing it picks the photo, analyzes it, and remembers the answer',
      () async {
        bloc
          ..add(const MealScanRequested(MealPhotoSource.camera))
          ..add(const MealScanConsentAnswered(allowed: true));
        final state = await settle();

        expect(state.status, MealScanStatus.done);
        expect(state.scanned!.name, 'Chicken and rice bowl');
        expect(state.photo!.bytes, fakePhotoBytes);
        expect(picker.sources, [MealPhotoSource.camera]);
        expect(await repository.photoConsent(), isTrue);

        // Later scans do not ask again.
        bloc
          ..add(const MealScanReset())
          ..add(const MealScanRequested(MealPhotoSource.gallery));
        expect((await settle()).status, MealScanStatus.done);
        expect(picker.sources.last, MealPhotoSource.gallery);
      },
    );

    test(
      '"Not now" sends nothing and stores nothing, so it asks again',
      () async {
        bloc
          ..add(const MealScanRequested(MealPhotoSource.camera))
          ..add(const MealScanConsentAnswered(allowed: false));
        expect((await settle()).status, MealScanStatus.idle);
        expect(remote.requests, isEmpty);
        expect(await repository.photoConsent(), isNull);

        bloc.add(const MealScanRequested(MealPhotoSource.camera));
        expect((await settle()).status, MealScanStatus.needsConsent);
      },
    );

    test(
      'cancelling the camera returns to idle without calling the service',
      () async {
        await repository.setPhotoConsent(true);
        picker.cancel = true;

        bloc.add(const MealScanRequested(MealPhotoSource.camera));

        expect((await settle()).status, MealScanStatus.idle);
        expect(remote.requests, isEmpty);
      },
    );

    test(
      'a photo that is not food, an unavailable service, and a denied camera are reported',
      () async {
        await repository.setPhotoConsent(true);

        remote.error = const MealScanException(MealScanFailure.notFood);
        bloc.add(const MealScanRequested(MealPhotoSource.camera));
        var state = await settle();
        expect(state.status, MealScanStatus.failure);
        expect(state.failure, MealScanFailure.notFood);

        remote.error = null;
        picker.error = const MealScanException(
          MealScanFailure.permissionDenied,
        );
        bloc.add(const MealScanRequested(MealPhotoSource.camera));
        state = await settle();
        expect(state.failure, MealScanFailure.permissionDenied);

        picker.error = null;
        remote.error = const MealScanException(MealScanFailure.unavailable);
        bloc.add(const MealScanRequested(MealPhotoSource.camera));
        state = await settle();
        expect(state.failure, MealScanFailure.unavailable);
      },
    );

    test('a second request while analyzing is ignored', () async {
      await repository.setPhotoConsent(true);
      remote.gate = Completer<void>();

      bloc
        ..add(const MealScanRequested(MealPhotoSource.camera))
        ..add(const MealScanRequested(MealPhotoSource.gallery));
      expect((await settle()).status, MealScanStatus.analyzing);
      expect(picker.sources, [MealPhotoSource.camera]);

      remote.gate!.complete();
      expect((await settle()).status, MealScanStatus.done);
      expect(remote.requests, hasLength(1));
    });
  });

  group('MealsBloc draft from a scan', () {
    late MealsBloc meals;

    MealsBloc build() {
      final repository = InMemoryMealsRepository(seedDefaultIfEmpty: false);
      return MealsBloc(
        getRecentMeals: GetRecentMeals(repository),
        saveMeal: SaveMeal(repository),
        deleteMeal: DeleteMeal(repository),
        mealsRepository: repository,
      );
    }

    tearDown(() => meals.close());

    Future<MealDraftSnapshot> scanDraft(
      MealsBloc bloc,
      ScannedMeal scanned,
    ) async {
      bloc.add(MealScanResultReady(scanned, photoBytes: fakePhotoBytes));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final d = bloc.state.draft!;
      return (draft: d, foods: d.foods);
    }

    test('the draft follows the photo\'s estimate, per food', () async {
      meals = build();
      final scanned = ScannedMealMapper.fromJson(chickenBowlScan())!;

      final result = await scanDraft(meals, scanned);

      expect(result.draft.name, 'Chicken and rice bowl');
      expect(result.draft.source, 'scan');
      expect(result.draft.imageUrl, isEmpty, reason: 'the photo is not stored');
      expect(result.draft.photoBytes, fakePhotoBytes);
      expect(result.draft.scanNote, contains('confidence: medium'));
      expect(result.draft.scanNote, contains('Portion sizes are guessed.'));
      expect(result.foods.map((f) => f.name), [
        'Grilled chicken',
        'White rice',
        'Mozzarella',
      ]);
      final chicken = result.foods.first;
      expect(chicken.amount, '120');
      expect(chicken.unit, 'g');
      expect(chicken.calculatedCalories, 198);
      expect(result.draft.nutrition.calories, greaterThan(400));
    });

    test('a different photo gives a different draft', () async {
      meals = build();
      final soup = ScannedMealFixture.soup();

      final result = await scanDraft(meals, soup);

      expect(result.draft.name, 'Lentil soup');
      expect(result.foods.single.name, 'Lentils');
    });

    test('a food that matches the user\'s allergy is flagged', () async {
      meals = build();
      final scanned = ScannedMealMapper.fromJson(chickenBowlScan())!;

      final result = await scanDraft(meals, scanned);

      final mozzarella = result.foods.firstWhere((f) => f.name == 'Mozzarella');
      expect(mozzarella.allergens, {'Milk'});
      expect(result.foods.first.allergens, isEmpty);
    });
  });
}

typedef MealDraftSnapshot = ({dynamic draft, List<dynamic> foods});

abstract final class ScannedMealFixture {
  static ScannedMeal soup() => const ScannedMeal(
    name: 'Lentil soup',
    items: [
      ScannedFood(
        name: 'Lentils',
        grams: 250,
        calories: 290,
        protein: 20,
        carbs: 50,
        fat: 1,
      ),
    ],
  );
}

Matcher _failure(MealScanFailure failure) =>
    isA<MealScanException>().having((e) => e.failure, 'failure', failure);

/// A [FunctionsClient] whose every call fails with [error].
class _ThrowingFunctions implements FunctionsClient {
  _ThrowingFunctions(this.error);

  final FunctionException error;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #invoke) {
      return Future<FunctionResponse>.error(error);
    }
    return super.noSuchMethod(invocation);
  }
}
