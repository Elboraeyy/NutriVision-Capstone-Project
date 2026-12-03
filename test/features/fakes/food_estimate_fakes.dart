import 'package:nutrivision_capstone_project/features/nutrition/data/datasources/food_estimate_remote_data_source.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/entities/food_estimate_exception.dart';

/// The proxy's answer for "koshary".
const koshariJson = <String, dynamic>{
  'name': 'Koshari',
  'caloriesPer100g': 160,
  'proteinPer100g': 5.5,
  'carbsPer100g': 29,
  'fatPer100g': 2.8,
};

/// AI food check that answers from [answers] (null: not a food), or throws
/// [failure]; it records every name it is asked.
class FakeFoodEstimateRemote implements FoodEstimateRemoteDataSource {
  FakeFoodEstimateRemote(this.answers, {this.failure});

  final Map<String, Map<String, dynamic>?> answers;
  final FoodEstimateFailure? failure;
  final asked = <String>[];

  @override
  Future<Map<String, dynamic>?> estimate(String name) async {
    asked.add(name);
    final failing = failure;
    if (failing != null) throw FoodEstimateException(failing);
    return answers[name];
  }
}
