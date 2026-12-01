import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/home_dashboard.dart';
import '../../domain/repositories/home_repository.dart';
import '../../domain/usecases/get_home_dashboard.dart';
import '../../domain/usecases/swap_home_suggestion.dart';

enum HomeStatus { initial, loading, loaded, failure }

class HomeState {
  const HomeState({
    this.status = HomeStatus.initial,
    this.dashboard,
    this.selectedTab = 0,
    this.isSwappingSuggestion = false,
    this.suggestionSwapFailed = false,
    this.message,
  });

  final HomeStatus status;
  final HomeDashboard? dashboard;
  final int selectedTab;

  /// A suggestion swap is in progress.
  final bool isSwappingSuggestion;

  /// The last suggestion swap failed; cleared by the next state change.
  final bool suggestionSwapFailed;
  final String? message;

  HomeState copyWith({
    HomeStatus? status,
    HomeDashboard? dashboard,
    int? selectedTab,
    bool? isSwappingSuggestion,
    bool suggestionSwapFailed = false,
    String? message,
  }) {
    return HomeState(
      status: status ?? this.status,
      dashboard: dashboard ?? this.dashboard,
      selectedTab: selectedTab ?? this.selectedTab,
      isSwappingSuggestion: isSwappingSuggestion ?? this.isSwappingSuggestion,
      suggestionSwapFailed: suggestionSwapFailed,
      message: message,
    );
  }
}

abstract class HomeEvent {
  const HomeEvent();
}

class HomeDashboardRequested extends HomeEvent {
  const HomeDashboardRequested();
}

class HomeTabSelected extends HomeEvent {
  const HomeTabSelected(this.index);

  final int index;
}

/// Dispatched when the user asks for a different AI meal suggestion.
class HomeSuggestionSwapRequested extends HomeEvent {
  const HomeSuggestionSwapRequested();
}

class _HomeExternalRefreshRequested extends HomeEvent {
  const _HomeExternalRefreshRequested();
}

class HomeBloc extends Bloc<HomeEvent, HomeState> {
  HomeBloc(
    this._getHomeDashboard, {
    HomeRepository? repository,
    SwapHomeSuggestion? swapSuggestion,
  }) : _swapSuggestion = swapSuggestion,
       super(const HomeState()) {
    on<HomeDashboardRequested>(_onDashboardRequested);
    on<HomeTabSelected>(_onTabSelected);
    on<HomeSuggestionSwapRequested>(_onSuggestionSwapRequested);
    on<_HomeExternalRefreshRequested>(_onExternalRefresh);

    _changesSub = repository?.changes.listen((_) {
      if (!isClosed) {
        add(const _HomeExternalRefreshRequested());
      }
    });
  }

  final GetHomeDashboard _getHomeDashboard;
  final SwapHomeSuggestion? _swapSuggestion;
  StreamSubscription<void>? _changesSub;

  Future<void> _onDashboardRequested(
    HomeDashboardRequested event,
    Emitter<HomeState> emit,
  ) async {
    if (state.dashboard == null) {
      emit(state.copyWith(status: HomeStatus.loading, message: null));
    }
    try {
      final dashboard = await _getHomeDashboard();
      emit(state.copyWith(status: HomeStatus.loaded, dashboard: dashboard));
    } catch (error) {
      emit(
        state.copyWith(status: HomeStatus.failure, message: error.toString()),
      );
    }
  }

  Future<void> _onExternalRefresh(
    _HomeExternalRefreshRequested event,
    Emitter<HomeState> emit,
  ) async {
    try {
      final dashboard = await _getHomeDashboard();
      emit(state.copyWith(status: HomeStatus.loaded, dashboard: dashboard));
    } catch (_) {}
  }

  Future<void> _onSuggestionSwapRequested(
    HomeSuggestionSwapRequested event,
    Emitter<HomeState> emit,
  ) async {
    final swap = _swapSuggestion;
    if (swap == null || state.isSwappingSuggestion) return;
    emit(state.copyWith(isSwappingSuggestion: true));
    try {
      final dashboard = await swap();
      emit(
        state.copyWith(
          status: HomeStatus.loaded,
          dashboard: dashboard,
          isSwappingSuggestion: false,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(isSwappingSuggestion: false, suggestionSwapFailed: true),
      );
    }
  }

  void _onTabSelected(HomeTabSelected event, Emitter<HomeState> emit) {
    emit(state.copyWith(selectedTab: event.index));
  }

  @override
  Future<void> close() {
    _changesSub?.cancel();
    return super.close();
  }
}
