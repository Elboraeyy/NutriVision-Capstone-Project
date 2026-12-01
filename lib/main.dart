import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'core/config/supabase_config.dart';
import 'core/storage/legacy_account_data_cleanup.dart';
import 'core/storage/local_key_value_store.dart';
import 'features/auth/data/datasources/firebase_auth_remote_data_source.dart';
import 'features/auth/data/datasources/user_profile_remote_data_source.dart';
import 'features/auth/data/repositories/firebase_auth_repository.dart';
import 'features/recommendations/data/datasources/supabase_meal_catalog_remote_data_source.dart';
import 'firebase_options.dart';

// Kept as a public export so existing tests and platform entry points can
// continue importing the root app from main.dart.
export 'app/app.dart' show NutriVisionApp;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  Bloc.observer = appBlocObserver;
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  // Initialize Firebase.
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Initialize Supabase.
  final config = SupabaseConfig.fromEnvironment().validated();
  await Supabase.initialize(
    url: config.url,
    anonKey: config.anonKey,
    // Authentication is not used yet; skip deep-link session detection.
    authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
  );

  // Remove data left by the old on-device accounts (runs once per install;
  // see LegacyAccountDataCleanup for exactly which keys).
  final localStore = SharedPreferencesKeyValueStore();
  try {
    await LegacyAccountDataCleanup(localStore).run();
  } on Object {
    // Never block startup; the cleanup retries on the next launch.
  }

  // Firebase Authentication, with user profiles in Firestore (users/{uid}).
  final authRepository = FirebaseAuthRepository(
    authDataSource: FirebaseAuthRemoteDataSourceImpl(
      FirebaseAuth.instance,
      iosClientId: DefaultFirebaseOptions.ios.iosClientId,
    ),
    profileDataSource: FirestoreUserProfileRemoteDataSource(
      FirebaseFirestore.instance,
    ),
    store: localStore,
  );

  runApp(
    NutriVisionApp(
      mealCatalogDataSource: SupabaseMealCatalogRemoteDataSource(
        Supabase.instance.client,
      ),
      authRepository: authRepository,
    ),
  );
}
