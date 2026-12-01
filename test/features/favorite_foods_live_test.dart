import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/features/auth/data/repositories/in_memory_auth_repository.dart';
import 'package:nutrivision_capstone_project/features/nutrition/data/repositories/in_memory_nutrition_repository.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/usecases/get_favorite_foods.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/usecases/search_foods.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/usecases/toggle_favorite_food.dart';
import 'package:nutrivision_capstone_project/features/nutrition/presentation/bloc/food_catalog_bloc.dart';

import 'fakes/favorite_foods_remote_fake.dart';

/// Favorite foods update while the food finder is open, including stars
/// changed on another device (docs/user-data-architecture.md, D8).
void main() {
  late InMemoryAuthRepository auth;
  late FakeFavoriteFoodsRemote remote;
  late InMemoryNutritionRepository repository;
  late int announced;
  late StreamSubscription<void> sub;

  setUp(() async {
    auth = InMemoryAuthRepository();
    remote = FakeFavoriteFoodsRemote();
    repository = InMemoryNutritionRepository(
      authRepository: auth,
      favoriteFoodsRemote: remote,
    );
    announced = 0;
    sub = repository.favoriteFoodsChanges.listen((_) => announced++);
    await auth.signIn(email: 'a@test.com', password: 'Password1');
    await repository.getFavoriteFoodIds();
    await _settle();
    announced = 0;
  });

  tearDown(() async {
    await sub.cancel();
    repository.dispose();
  });

  group('NutritionRepository.favoriteFoodsChanges', () {
    test('another device\'s star is announced', () async {
      remote.otherDevice('a@test.com', {'salmon-fillet'});
      await _settle();

      expect(announced, 1);
      expect(await repository.getFavoriteFoodIds(), {'salmon-fillet'});
    });

    test('this device\'s toggle is announced once, not its echo', () async {
      await repository.toggleFavoriteFood('eggs');
      await _settle();

      expect(remote.idsOf('a@test.com'), {'eggs'});
      expect(announced, 1);
    });

    test('a previous account\'s change is not announced', () async {
      await auth.signIn(email: 'b@test.com', password: 'Password1');
      await repository.getFavoriteFoodIds();
      await _settle();
      announced = 0;

      remote.otherDevice('a@test.com', {'tofu'});
      await _settle();

      expect(announced, 0);
      expect(await repository.getFavoriteFoodIds(), isEmpty);
    });

    test('device-only favorites announce toggles', () async {
      final local = InMemoryNutritionRepository(store: InMemoryKeyValueStore());
      addTearDown(local.dispose);
      var localAnnounced = 0;
      final localSub = local.favoriteFoodsChanges.listen(
        (_) => localAnnounced++,
      );
      addTearDown(localSub.cancel);

      await local.toggleFavoriteFood('eggs');
      await _settle();

      expect(localAnnounced, 1);
    });
  });

  group('FoodCatalogBloc', () {
    late FoodCatalogBloc bloc;

    setUp(() {
      bloc = FoodCatalogBloc(
        searchFoods: SearchFoods(repository),
        getFavoriteFoods: GetFavoriteFoods(repository),
        toggleFavoriteFood: ToggleFavoriteFood(repository),
        repository: repository,
      );
    });

    tearDown(() => bloc.close());

    test('loads foods and favorites, then searches', () async {
      remote.otherDevice('a@test.com', {'eggs'});
      bloc.add(const FoodCatalogStarted());
      await _settle();

      expect(bloc.state.status, FoodCatalogStatus.loaded);
      expect(bloc.state.foods, isNotEmpty);
      expect(bloc.state.favoriteIds, {'eggs'});

      bloc.add(const FoodCatalogSearched('salmon'));
      await _settle();
      expect(bloc.state.query, 'salmon');
      expect(
        bloc.state.foods.map((f) => f.id),
        everyElement(contains('salmon')),
      );
    });

    test('a star from another device shows while open', () async {
      bloc.add(const FoodCatalogStarted());
      await _settle();
      expect(bloc.state.favoriteIds, isEmpty);

      remote.otherDevice('a@test.com', {'tofu'});
      await _settle();

      expect(bloc.state.favoriteIds, {'tofu'});
    });

    test('toggling stars and unstars', () async {
      bloc.add(const FoodCatalogStarted());
      await _settle();

      bloc.add(const FoodFavoriteToggled('eggs'));
      await _settle();
      expect(bloc.state.favoriteIds, {'eggs'});

      bloc.add(const FoodFavoriteToggled('eggs'));
      await _settle();
      expect(bloc.state.favoriteIds, isEmpty);
    });
  });
}

Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}
