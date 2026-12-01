import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'core/config/supabase_config.dart';
import 'features/recommendations/data/datasources/supabase_meal_catalog_remote_data_source.dart';

// Kept as a public export so existing tests and platform entry points can
// continue importing the root app from main.dart.
export 'app/app.dart' show NutriVisionApp;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  Bloc.observer = appBlocObserver;
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  // Initialize Supabase.
  final config = SupabaseConfig.fromEnvironment().validated();
  await Supabase.initialize(
    url: config.url,
    anonKey: config.anonKey,
    // Authentication is not used yet; skip deep-link session detection.
    authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
  );

  runApp(
    NutriVisionApp(
      mealCatalogDataSource: SupabaseMealCatalogRemoteDataSource(
        Supabase.instance.client,
      ),
    ),
  );
}
