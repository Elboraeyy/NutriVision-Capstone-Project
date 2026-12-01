import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/meal_dto.dart';
import 'meal_catalog_remote_data_source.dart';

/// Reads the meal catalog from Supabase with the public anon key.
///
/// Relies on the catalog's existing read-only RLS policies; it never writes.
class SupabaseMealCatalogRemoteDataSource
    implements MealCatalogRemoteDataSource {
  SupabaseMealCatalogRemoteDataSource(
    this._client, {
    this.timeout = const Duration(seconds: 20),
  });

  final SupabaseClient _client;
  final Duration timeout;

  static const _unavailable =
      'The recipe catalog is unavailable right now. '
      'Check your connection and try again.';

  @override
  Future<List<MealDto>> fetchMeals() async {
    final List<dynamic> rows;
    try {
      rows = await _client
          .from('meals')
          .select(MealDto.selectQuery)
          .order('name', ascending: true)
          .timeout(timeout);
    } catch (error) {
      // Timeouts, PostgrestException (RLS, schema), and transport errors all
      // surface as one user-safe failure; the cause is kept for debugging.
      throw MealCatalogException(_unavailable, cause: error);
    }
    return parseRows(rows);
  }

  /// Parses PostgREST rows, skipping malformed meals instead of failing the
  /// whole catalog.
  @visibleForTesting
  static List<MealDto> parseRows(List<dynamic> rows) {
    final meals = <MealDto>[];
    var skipped = 0;
    for (final row in rows) {
      if (row is! Map) {
        skipped++;
        continue;
      }
      try {
        meals.add(MealDto.fromJson(Map<String, dynamic>.from(row)));
      } on FormatException {
        skipped++;
      }
    }
    if (skipped > 0) {
      debugPrint('Meal catalog: skipped $skipped malformed row(s).');
    }
    return meals;
  }
}
