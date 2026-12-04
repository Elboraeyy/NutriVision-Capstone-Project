import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'core/config/supabase_config.dart';
import 'core/storage/firestore_fresh_start_cleanup.dart';
import 'core/storage/legacy_account_data_cleanup.dart';
import 'core/storage/local_key_value_store.dart';
import 'features/ai_assistant/data/datasources/ai_chat_remote_data_source.dart';
import 'features/meals/data/datasources/meal_scan_remote_data_source.dart';
import 'features/nutrition/data/datasources/food_estimate_remote_data_source.dart';
import 'features/meals/data/repositories/image_picker_meal_photo_picker.dart';
import 'features/auth/data/datasources/firebase_auth_remote_data_source.dart';
import 'features/auth/data/datasources/user_profile_remote_data_source.dart';
import 'features/auth/data/repositories/firebase_auth_repository.dart';
import 'features/meal_plan/data/datasources/meal_plans_remote_data_source.dart';
import 'features/meal_plan/data/datasources/plan_recipes_remote_data_source.dart';
import 'features/profile/data/datasources/image_picker_profile_photo_picker.dart';
import 'features/meals/data/datasources/meal_logs_remote_data_source.dart';
import 'features/nutrition/data/datasources/favorite_foods_remote_data_source.dart';
import 'features/onboarding/data/datasources/onboarding_remote_data_source.dart';
import 'features/profile/data/datasources/account_data_remote_data_source.dart';
import 'features/profile/data/datasources/profile_settings_remote_data_source.dart';
import 'features/recommendations/data/datasources/saved_recipes_remote_data_source.dart';
import 'features/recommendations/data/datasources/supabase_meal_catalog_remote_data_source.dart';
import 'features/water_tracker/data/datasources/firestore_water_data_source.dart';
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

  // Per-user data now lives in Firestore: remove the old device copies once
  // (fresh start; see FirestoreFreshStartCleanup for exactly which keys).
  try {
    await FirestoreFreshStartCleanup(localStore).run();
  } on Object {
    // Never block startup; the cleanup retries on the next launch.
  }

  // Per-user data lives in Firestore under users/{uid}. Keep an offline cache
  // on every platform (Android/iOS default to it; web needs it set) so the
  // app works offline and syncs later. Must be set before any other use.
  final firestore = FirebaseFirestore.instance;
  firestore.settings = const Settings(persistenceEnabled: true);

  // Firebase Authentication, with user profiles in Firestore (users/{uid}).
  final authRepository = FirebaseAuthRepository(
    authDataSource: FirebaseAuthRemoteDataSourceImpl(
      FirebaseAuth.instance,
      iosClientId: DefaultFirebaseOptions.ios.iosClientId,
    ),
    profileDataSource: FirestoreUserProfileRemoteDataSource(firestore),
    store: localStore,
    // Give this account's queued writes a chance to reach the server before
    // signing out; they would be rejected under another account.
    waitForPendingWrites: firestore.waitForPendingWrites,
  );

  runApp(
    NutriVisionApp(
      mealCatalogDataSource: SupabaseMealCatalogRemoteDataSource(
        Supabase.instance.client,
      ),
      authRepository: authRepository,
      savedRecipesRemoteDataSource: FirestoreSavedRecipesRemoteDataSource(
        firestore,
      ),
      favoriteFoodsRemoteDataSource: FirestoreFavoriteFoodsRemoteDataSource(
        firestore,
      ),
      onboardingRemoteDataSource: FirestoreOnboardingRemoteDataSource(
        firestore,
      ),
      profileSettingsRemoteDataSource: FirestoreProfileSettingsRemoteDataSource(
        firestore,
      ),
      mealLogsRemoteDataSource: FirestoreMealLogsRemoteDataSource(firestore),
      waterDataSource: FirestoreWaterDataSource(
        firestore,
        () => authRepository.currentScopeId,
      ),
      mealPlansRemoteDataSource: FirestoreMealPlansRemoteDataSource(firestore),
      // Recipes Gemini writes to mix into generated plans, through the same
      // Edge Function (mode "plan"); nothing is stored there.
      planRecipesRemoteDataSource: SupabasePlanRecipesRemoteDataSource(
        Supabase.instance.client.functions,
        authRepository.getIdToken,
      ),
      accountDataRemoteDataSource: FirestoreAccountDataRemoteDataSource(
        firestore,
      ),
      // Gemini through the Supabase Edge Function `ai-chat`: the model key
      // lives only there. The user's Firebase ID token proves who asks.
      aiChatRemoteDataSource: SupabaseAiChatRemoteDataSource(
        Supabase.instance.client.functions,
        authRepository.getIdToken,
      ),
      // Meal photo scan: the photo is reduced on the device, sent once to
      // Gemini through the same Edge Function, and never saved.
      mealScanRemoteDataSource: SupabaseMealScanRemoteDataSource(
        Supabase.instance.client.functions,
        authRepository.getIdToken,
      ),
      // Typed food check: only the food name is sent, through the same Edge
      // Function, to correct it and estimate its nutrition.
      foodEstimateRemoteDataSource: SupabaseFoodEstimateRemoteDataSource(
        Supabase.instance.client.functions,
        authRepository.getIdToken,
      ),
      mealPhotoPicker: ImagePickerMealPhotoPicker(),
      // The profile photo stays on the device (no file storage is approved).
      profilePhotoPicker: ImagePickerProfilePhotoPicker(),
    ),
  );
}
