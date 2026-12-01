import 'dart:async';

import 'package:nutrivision_capstone_project/features/nutrition/data/datasources/favorite_foods_remote_data_source.dart';

/// Favorite foods per account, like `users/{uid}/favoriteFoods`. Every
/// listener gets the current set when it starts and after each change;
/// [otherDevice] plays a change synced from another device.
class FakeFavoriteFoodsRemote implements FavoriteFoodsRemoteDataSource {
  final Map<String, Set<String>> _ids = {};
  final Map<String, List<StreamController<Set<String>>>> _listeners = {};

  Set<String> idsOf(String uid) => Set.of(_ids[uid] ?? const <String>{});

  void otherDevice(String uid, Set<String> ids) {
    _ids[uid] = Set.of(ids);
    _emit(uid);
  }

  void _emit(String uid) {
    for (final listener in List.of(_listeners[uid] ?? const [])) {
      if (!listener.isClosed) listener.add(idsOf(uid));
    }
  }

  @override
  Stream<Set<String>> watchFavoriteFoodIds(String uid) {
    late final StreamController<Set<String>> controller;
    controller = StreamController<Set<String>>(
      onListen: () {
        if (!controller.isClosed) controller.add(idsOf(uid));
      },
      onCancel: () => _listeners[uid]?.remove(controller),
    );
    _listeners.putIfAbsent(uid, () => []).add(controller);
    return controller.stream;
  }

  @override
  Future<void> add(String uid, String foodId) async {
    (_ids[uid] ??= {}).add(foodId);
    _emit(uid);
  }

  @override
  Future<void> remove(String uid, String foodId) async {
    _ids[uid]?.remove(foodId);
    _emit(uid);
  }
}
