import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/food_nutrition_item.dart';
import '../../domain/repositories/nutrition_repository.dart';
import '../../domain/usecases/get_favorite_foods.dart';
import '../../domain/usecases/search_foods.dart';
import '../../domain/usecases/toggle_favorite_food.dart';

enum FoodCatalogStatus { initial, loading, loaded, failure }

class FoodCatalogState {
  const FoodCatalogState({
    this.status = FoodCatalogStatus.initial,
    this.query = '',
    this.foods = const [],
    this.favoriteIds = const {},
  });

  final FoodCatalogStatus status;
  final String query;

  /// Foods matching [query].
  final List<FoodNutritionItem> foods;

  /// The user's starred food ids, kept current while the screen is open
  /// (including changes from another device).
  final Set<String> favoriteIds;

  FoodCatalogState copyWith({
    FoodCatalogStatus? status,
    String? query,
    List<FoodNutritionItem>? foods,
    Set<String>? favoriteIds,
  }) => FoodCatalogState(
    status: status ?? this.status,
    query: query ?? this.query,
    foods: foods ?? this.foods,
    favoriteIds: favoriteIds ?? this.favoriteIds,
  );
}

abstract class FoodCatalogEvent {
  const FoodCatalogEvent();
}

/// A food finder opened: load all foods and the favorites.
class FoodCatalogStarted extends FoodCatalogEvent {
  const FoodCatalogStarted();
}

/// The search text changed.
class FoodCatalogSearched extends FoodCatalogEvent {
  const FoodCatalogSearched(this.query);

  final String query;
}

/// The user starred or unstarred a food.
class FoodFavoriteToggled extends FoodCatalogEvent {
  const FoodFavoriteToggled(this.foodId);

  final String foodId;
}

class _FoodFavoritesChanged extends FoodCatalogEvent {
  const _FoodFavoritesChanged();
}

/// Food search and favorite foods for the food finder (Add Manually).
class FoodCatalogBloc extends Bloc<FoodCatalogEvent, FoodCatalogState> {
  FoodCatalogBloc({
    required SearchFoods searchFoods,
    required GetFavoriteFoods getFavoriteFoods,
    required ToggleFavoriteFood toggleFavoriteFood,
    NutritionRepository? repository,
  }) : _searchFoods = searchFoods,
       _getFavorites = getFavoriteFoods,
       _toggleFavorite = toggleFavoriteFood,
       super(const FoodCatalogState()) {
    on<FoodCatalogStarted>(_onStarted);
    on<FoodCatalogSearched>(_onSearched);
    on<FoodFavoriteToggled>(_onFavoriteToggled);
    on<_FoodFavoritesChanged>(_onFavoritesChanged);
    _favoritesSub = repository?.favoriteFoodsChanges.listen((_) {
      if (!isClosed) add(const _FoodFavoritesChanged());
    });
  }

  final SearchFoods _searchFoods;
  final GetFavoriteFoods _getFavorites;
  final ToggleFavoriteFood _toggleFavorite;
  StreamSubscription<void>? _favoritesSub;

  /// Increments per search, so only the latest search's results are shown.
  int _searchSequence = 0;

  Future<void> _onStarted(
    FoodCatalogStarted event,
    Emitter<FoodCatalogState> emit,
  ) async {
    emit(state.copyWith(status: FoodCatalogStatus.loading, query: ''));
    final sequence = ++_searchSequence;
    try {
      final foods = await _searchFoods('');
      final favorites = await _getFavorites();
      if (sequence != _searchSequence) return;
      emit(
        state.copyWith(
          status: FoodCatalogStatus.loaded,
          foods: foods,
          favoriteIds: favorites,
        ),
      );
    } on Object {
      emit(state.copyWith(status: FoodCatalogStatus.failure));
    }
  }

  Future<void> _onSearched(
    FoodCatalogSearched event,
    Emitter<FoodCatalogState> emit,
  ) async {
    final sequence = ++_searchSequence;
    emit(state.copyWith(query: event.query));
    try {
      final foods = await _searchFoods(event.query);
      if (sequence != _searchSequence) return;
      emit(state.copyWith(status: FoodCatalogStatus.loaded, foods: foods));
    } on Object {
      if (sequence != _searchSequence) return;
      emit(state.copyWith(status: FoodCatalogStatus.failure));
    }
  }

  Future<void> _onFavoriteToggled(
    FoodFavoriteToggled event,
    Emitter<FoodCatalogState> emit,
  ) async {
    try {
      final favorites = await _toggleFavorite(event.foodId);
      emit(state.copyWith(favoriteIds: favorites));
    } on Object {
      // The star keeps its previous state.
    }
  }

  Future<void> _onFavoritesChanged(
    _FoodFavoritesChanged event,
    Emitter<FoodCatalogState> emit,
  ) async {
    try {
      // Read the state only after the await, so a search that finished
      // meanwhile is not overwritten.
      final favorites = await _getFavorites();
      emit(state.copyWith(favoriteIds: favorites));
    } on Object {
      // Keep the shown favorites.
    }
  }

  @override
  Future<void> close() {
    _favoritesSub?.cancel();
    return super.close();
  }
}
