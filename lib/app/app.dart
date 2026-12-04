import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'day_change_watcher.dart';
import 'observer/app_bloc_observer.dart';
import 'router/app_router.dart';
import '../core/storage/local_key_value_store.dart';
import '../core/theme/app_theme.dart';
import '../features/ai_assistant/data/repositories/in_memory_ai_assistant_repository.dart';
import '../features/ai_assistant/domain/repositories/ai_assistant_repository.dart';
import '../features/ai_assistant/domain/usecases/clear_ai_chat_history.dart';
import '../features/ai_assistant/domain/usecases/get_ai_chat_history.dart';
import '../features/ai_assistant/domain/usecases/send_ai_message.dart';
import '../features/ai_assistant/presentation/bloc/ai_assistant_bloc.dart';
import '../features/ai_assistant/data/datasources/ai_chat_remote_data_source.dart';
import '../features/auth/data/repositories/in_memory_auth_repository.dart';
import '../features/auth/domain/repositories/auth_repository.dart';
import '../features/auth/domain/usecases/sign_in.dart';
import '../features/auth/domain/usecases/sign_out.dart';
import '../features/auth/domain/usecases/sign_up.dart';
import '../features/auth/presentation/bloc/auth_session_bloc.dart';
import '../features/auth/presentation/widgets/auth_session_guard.dart';
import '../features/home/data/repositories/in_memory_home_repository.dart';
import '../features/home/domain/repositories/home_repository.dart';
import '../features/home/domain/usecases/get_home_dashboard.dart';
import '../features/home/domain/usecases/swap_home_suggestion.dart';
import '../features/home/presentation/bloc/home_bloc.dart';
import '../features/meal_plan/data/datasources/meal_plans_remote_data_source.dart';
import '../features/auth/domain/usecases/update_display_name.dart';
import '../features/profile/data/datasources/image_picker_profile_photo_picker.dart';
import '../features/profile/data/repositories/local_profile_photo_repository.dart';
import '../features/profile/domain/repositories/profile_photo_repository.dart';
import '../features/profile/domain/usecases/manage_profile_photo.dart';
import '../features/profile/presentation/bloc/profile_identity_bloc.dart';
import '../features/meal_plan/data/datasources/plan_recipes_remote_data_source.dart';
import '../features/meal_plan/data/repositories/in_memory_meal_plan_repository.dart';
import '../features/meal_plan/domain/repositories/meal_plan_repository.dart';
import '../features/meal_plan/domain/usecases/add_meal_to_plan.dart';
import '../features/meal_plan/domain/usecases/approve_meal_plan.dart';
import '../features/meal_plan/domain/usecases/copy_meal_plan_day.dart';
import '../features/meal_plan/domain/usecases/cycle_alternative_meal.dart';
import '../features/meal_plan/domain/usecases/generate_ai_meal_plan.dart';
import '../features/meal_plan/domain/usecases/get_meal_plan.dart';
import '../features/meal_plan/presentation/bloc/meal_plan_bloc.dart';
import '../features/meals/data/datasources/meal_logs_remote_data_source.dart';
import '../features/meals/data/datasources/meal_scan_remote_data_source.dart';
import '../features/meals/data/repositories/ai_meal_scan_repository.dart';
import '../features/nutrition/data/datasources/food_estimate_remote_data_source.dart';
import '../features/nutrition/data/repositories/ai_food_estimate_repository.dart';
import '../features/nutrition/domain/repositories/food_estimate_repository.dart';
import '../features/meals/data/repositories/in_memory_meals_repository.dart';
import '../features/meals/data/repositories/no_meal_photo_picker.dart';
import '../features/meals/domain/repositories/meals_repository.dart';
import '../features/meals/domain/repositories/meal_scan_repository.dart';
import '../features/meals/domain/usecases/analyze_meal_photo.dart';
import '../features/meals/domain/usecases/delete_meal.dart';
import '../features/meals/domain/usecases/get_meal_photo_consent.dart';
import '../features/meals/domain/usecases/pick_meal_photo.dart';
import '../features/meals/domain/usecases/set_meal_photo_consent.dart';
import '../features/meals/domain/usecases/get_recent_meals.dart';
import '../features/meals/domain/usecases/save_meal.dart';
import '../features/meals/presentation/bloc/meal_scan_bloc.dart';
import '../features/meals/presentation/bloc/meals_bloc.dart';
import '../features/nutrition/data/datasources/favorite_foods_remote_data_source.dart';
import '../features/nutrition/data/repositories/in_memory_nutrition_repository.dart';
import '../features/nutrition/domain/repositories/nutrition_repository.dart';
import '../features/nutrition/domain/usecases/estimate_food_nutrition.dart';
import '../features/nutrition/domain/usecases/find_best_food_match.dart';
import '../features/nutrition/domain/usecases/get_favorite_foods.dart';
import '../features/nutrition/domain/usecases/search_foods.dart';
import '../features/nutrition/domain/usecases/toggle_favorite_food.dart';
import '../features/nutrition/presentation/bloc/food_catalog_bloc.dart';
import '../features/nutrition/presentation/cubit/food_check_cubit.dart';
import '../features/onboarding/data/datasources/onboarding_remote_data_source.dart';
import '../features/onboarding/data/repositories/in_memory_onboarding_repository.dart';
import '../features/onboarding/domain/repositories/onboarding_repository.dart';
import '../features/onboarding/domain/usecases/complete_onboarding.dart';
import '../features/onboarding/domain/usecases/save_onboarding_draft.dart';
import '../features/onboarding/presentation/bloc/onboarding_bloc.dart';
import '../features/profile/data/datasources/account_data_remote_data_source.dart';
import '../features/profile/data/datasources/profile_settings_remote_data_source.dart';
import '../features/profile/data/repositories/in_memory_profile_repository.dart';
import '../features/profile/domain/repositories/profile_repository.dart';
import '../features/profile/domain/usecases/clear_user_data.dart';
import '../features/profile/domain/usecases/delete_account.dart';
import '../features/profile/domain/usecases/export_user_data.dart';
import '../features/profile/domain/usecases/get_profile_settings.dart';
import '../features/profile/domain/usecases/save_profile_settings.dart';
import '../features/profile/presentation/bloc/profile_bloc.dart';
import '../features/progress/data/repositories/in_memory_progress_repository.dart';
import '../features/progress/domain/repositories/progress_repository.dart';
import '../features/progress/domain/usecases/get_progress_snapshot.dart';
import '../features/progress/presentation/bloc/progress_bloc.dart';
import '../features/recommendations/data/datasources/meal_catalog_remote_data_source.dart';
import '../features/recommendations/data/datasources/saved_recipes_remote_data_source.dart';
import '../features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import '../features/recommendations/data/repositories/supabase_recommendations_repository.dart';
import '../features/recommendations/domain/repositories/recommendations_repository.dart';
import '../features/recommendations/domain/usecases/get_recipe_details.dart';
import '../features/recommendations/domain/usecases/get_recommended_recipes.dart';
import '../features/recommendations/domain/usecases/get_saved_recipes.dart';
import '../features/recommendations/domain/usecases/search_recipes.dart';
import '../features/recommendations/domain/usecases/toggle_save_recipe.dart';
import '../features/recommendations/presentation/bloc/recommendations_bloc.dart';
import '../features/water_tracker/data/datasources/water_local_data_source.dart';
import '../features/water_tracker/data/repositories/water_repository_impl.dart';
import '../features/water_tracker/domain/repositories/water_repository.dart';
import '../features/water_tracker/domain/usecases/add_water.dart';
import '../features/water_tracker/domain/usecases/get_today_water.dart';
import '../features/water_tracker/presentation/bloc/water_bloc.dart';

/// Root application widget.
///
/// Wires shared persistence, interconnected domain repositories, and feature
/// state managers in one composition root so UI screens rely on single sources
/// of truth instead of isolated placeholder fixtures.
class NutriVisionApp extends StatelessWidget {
  const NutriVisionApp({
    super.key,
    this.mealCatalogDataSource,
    this.authRepository,
    this.savedRecipesRemoteDataSource,
    this.favoriteFoodsRemoteDataSource,
    this.onboardingRemoteDataSource,
    this.profileSettingsRemoteDataSource,
    this.mealLogsRemoteDataSource,
    this.waterDataSource,
    this.accountDataRemoteDataSource,
    this.aiChatRemoteDataSource,
    this.mealScanRemoteDataSource,
    this.foodEstimateRemoteDataSource,
    this.mealPhotoPicker,
    this.mealPlansRemoteDataSource,
    this.planRecipesRemoteDataSource,
    this.profilePhotoPicker,
  });

  /// Remote meal catalog used for recommendations. `main.dart` passes the
  /// Supabase data source in production; when null (widget tests), the
  /// in-memory sample catalog is used instead.
  final MealCatalogRemoteDataSource? mealCatalogDataSource;

  /// Authentication. `main.dart` passes the Firebase repository in
  /// production; when null (widget tests), local accounts are used.
  final AuthRepository? authRepository;

  /// Per-account saved recipes. `main.dart` passes the Firestore data source
  /// in production; when null (widget tests), they are stored on the device.
  final SavedRecipesRemoteDataSource? savedRecipesRemoteDataSource;

  /// Per-account favorite foods. `main.dart` passes the Firestore data source
  /// in production; when null (widget tests), they are stored on the device.
  final FavoriteFoodsRemoteDataSource? favoriteFoodsRemoteDataSource;

  /// Per-account onboarding profile (goals, preferences, allergies, body
  /// metrics, targets). `main.dart` passes the Firestore data source in
  /// production; when null (widget tests), it is stored on the device.
  final OnboardingRemoteDataSource? onboardingRemoteDataSource;

  /// Per-account settings (without the device-only notification
  /// permission). `main.dart` passes the Firestore data source in
  /// production; when null (widget tests), they are stored on the device.
  final ProfileSettingsRemoteDataSource? profileSettingsRemoteDataSource;

  /// Per-account logged meals. `main.dart` passes the Firestore data source
  /// in production; when null (widget tests), they are stored on the device.
  final MealLogsRemoteDataSource? mealLogsRemoteDataSource;

  /// Daily water. `main.dart` passes the Firestore data source (per account,
  /// one document per day) in production; when null (widget tests), water
  /// is stored on the device.
  final WaterLocalDataSource? waterDataSource;

  /// All of the account's cloud data, for the full export and account
  /// deletion. `main.dart` passes the Firestore data source in production;
  /// when null (widget tests), only device data is exported and deleted.
  final AccountDataRemoteDataSource? accountDataRemoteDataSource;

  /// The AI proxy (Gemini through a Supabase Edge Function); without it the
  /// assistant answers from its local rules.
  final AiChatRemoteDataSource? aiChatRemoteDataSource;

  /// The AI service that recognizes the meal in a photo; without it a photo
  /// scan reports that the service is unavailable.
  final MealScanRemoteDataSource? mealScanRemoteDataSource;

  /// The AI service that checks a typed food name (corrects it and
  /// estimates its nutrition); without it typed foods use the closest
  /// catalog match.
  final FoodEstimateRemoteDataSource? foodEstimateRemoteDataSource;

  /// The device camera and photo library; without it (tests) picking is
  /// cancelled.
  final MealPhotoPicker? mealPhotoPicker;

  /// The device camera and photo library for the profile photo; without it
  /// (tests) adding a photo is unavailable.
  final ProfilePhotoPicker? profilePhotoPicker;

  /// Per-account meal plans (one document per day). `main.dart` passes the
  /// Firestore data source in production; when null (widget tests), plans
  /// are stored on the device.
  final MealPlansRemoteDataSource? mealPlansRemoteDataSource;

  /// Recipes the AI writes for generated meal plans (Gemini through the
  /// `ai-chat` Edge Function). When null (widget tests), plans use the
  /// catalog alone.
  final PlanRecipesRemoteDataSource? planRecipesRemoteDataSource;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<LocalKeyValueStore>(
          create: (_) => SharedPreferencesKeyValueStore(),
        ),
        RepositoryProvider<AuthRepository>(
          create: (_) => authRepository ?? InMemoryAuthRepository(),
        ),
        RepositoryProvider<NutritionRepository>(
          create: (context) => InMemoryNutritionRepository(
            store: context.read<LocalKeyValueStore>(),
            authRepository: context.read<AuthRepository>(),
            favoriteFoodsRemote: favoriteFoodsRemoteDataSource,
          ),
        ),
        RepositoryProvider<OnboardingRepository>(
          create: (context) => InMemoryOnboardingRepository(
            store: context.read<LocalKeyValueStore>(),
            authRepository: context.read<AuthRepository>(),
            remote: onboardingRemoteDataSource,
          ),
        ),
        RepositoryProvider<WaterRepository>(
          create: (context) {
            final authRepo = context.read<AuthRepository>();
            return WaterRepositoryImpl(
              waterDataSource ??
                  SharedPreferencesWaterLocalDataSource(
                    null,
                    () => 'u:${authRepo.currentScopeId}:',
                  ),
              authRepository: authRepo,
              onboardingRepository: context.read<OnboardingRepository>(),
            );
          },
        ),
        RepositoryProvider<MealsRepository>(
          create: (context) => InMemoryMealsRepository(
            store: context.read<LocalKeyValueStore>(),
            authRepository: context.read<AuthRepository>(),
            seedDefaultIfEmpty: false,
            remote: mealLogsRemoteDataSource,
          ),
        ),
        RepositoryProvider<RecommendationsRepository>(
          create: (context) {
            final remote = mealCatalogDataSource;
            if (remote == null) {
              return InMemoryRecommendationsRepository(
                store: context.read<LocalKeyValueStore>(),
                authRepository: context.read<AuthRepository>(),
                onboardingRepository: context.read<OnboardingRepository>(),
                savedRecipesRemote: savedRecipesRemoteDataSource,
              );
            }
            return SupabaseRecommendationsRepository(
              remoteDataSource: remote,
              store: context.read<LocalKeyValueStore>(),
              authRepository: context.read<AuthRepository>(),
              onboardingRepository: context.read<OnboardingRepository>(),
              savedRecipesRemote: savedRecipesRemoteDataSource,
            );
          },
        ),
        RepositoryProvider<HomeRepository>(
          create: (context) => InMemoryHomeRepository(
            onboardingRepository: context.read<OnboardingRepository>(),
            mealsRepository: context.read<MealsRepository>(),
            waterRepository: context.read<WaterRepository>(),
            recommendationsRepository: context
                .read<RecommendationsRepository>(),
          ),
        ),
        RepositoryProvider<MealPlanRepository>(
          create: (context) => InMemoryMealPlanRepository(
            store: context.read<LocalKeyValueStore>(),
            authRepository: context.read<AuthRepository>(),
            onboardingRepository: context.read<OnboardingRepository>(),
            mealsRepository: context.read<MealsRepository>(),
            recommendationsRepository: context
                .read<RecommendationsRepository>(),
            remote: mealPlansRemoteDataSource,
            planRecipes: planRecipesRemoteDataSource,
          ),
        ),
        RepositoryProvider<ProgressRepository>(
          create: (context) => InMemoryProgressRepository(
            mealsRepository: context.read<MealsRepository>(),
            onboardingRepository: context.read<OnboardingRepository>(),
            authRepository: context.read<AuthRepository>(),
            waterRepository: context.read<WaterRepository>(),
            recommendationsRepository: context
                .read<RecommendationsRepository>(),
          ),
        ),
        RepositoryProvider<ProfileRepository>(
          create: (context) => InMemoryProfileRepository(
            store: context.read<LocalKeyValueStore>(),
            authRepository: context.read<AuthRepository>(),
            settingsRemote: profileSettingsRemoteDataSource,
            accountDataRemote: accountDataRemoteDataSource,
            onboardingRepository: context.read<OnboardingRepository>(),
            mealsRepository: context.read<MealsRepository>(),
            waterRepository: context.read<WaterRepository>(),
            recommendationsRepository: context
                .read<RecommendationsRepository>(),
          ),
        ),
        RepositoryProvider<ProfilePhotoRepository>(
          create: (context) => LocalProfilePhotoRepository(
            store: context.read<LocalKeyValueStore>(),
            authRepository: context.read<AuthRepository>(),
            picker: profilePhotoPicker ?? const NoProfilePhotoPicker(),
          ),
        ),
        RepositoryProvider<MealScanRepository>(
          create: (context) => AiMealScanRepository(
            remote: mealScanRemoteDataSource,
            store: context.read<LocalKeyValueStore>(),
          ),
        ),
        RepositoryProvider<FoodEstimateRepository>(
          create: (_) =>
              AiFoodEstimateRepository(remote: foodEstimateRemoteDataSource),
        ),
        RepositoryProvider<MealPhotoPicker>(
          create: (_) => mealPhotoPicker ?? const NoMealPhotoPicker(),
        ),
        RepositoryProvider<AiAssistantRepository>(
          create: (context) => InMemoryAiAssistantRepository(
            store: context.read<LocalKeyValueStore>(),
            authRepository: context.read<AuthRepository>(),
            onboardingRepository: context.read<OnboardingRepository>(),
            mealsRepository: context.read<MealsRepository>(),
            waterRepository: context.read<WaterRepository>(),
            recommendationsRepository: context
                .read<RecommendationsRepository>(),
            profileRepository: context.read<ProfileRepository>(),
            remote: aiChatRemoteDataSource,
          ),
        ),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (context) {
              final repository = context.read<AuthRepository>();
              return AuthSessionBloc(
                repository: repository,
                signIn: SignIn(repository),
                signUp: SignUp(repository),
                signOut: SignOut(repository),
              );
            },
          ),
          BlocProvider(
            create: (context) {
              final repository = context.read<OnboardingRepository>();
              return OnboardingBloc(
                initialProfile: repository.draft,
                saveDraft: SaveOnboardingDraft(repository),
                complete: CompleteOnboarding(repository),
                repository: repository,
              )..add(const OnboardingStarted());
            },
          ),
          BlocProvider(
            create: (context) {
              final repository = context.read<HomeRepository>();
              return HomeBloc(
                GetHomeDashboard(repository),
                repository: repository,
                swapSuggestion: SwapHomeSuggestion(repository),
              )..add(const HomeDashboardRequested());
            },
          ),
          BlocProvider(
            create: (context) {
              final repository = context.read<WaterRepository>();
              return WaterBloc(
                getTodayWater: GetTodayWater(repository),
                addWater: AddWater(repository),
                repository: repository,
              )..add(const WaterTrackerStarted());
            },
          ),
          BlocProvider(
            create: (context) {
              final repository = context.read<MealsRepository>();
              return MealsBloc(
                getRecentMeals: GetRecentMeals(repository),
                saveMeal: SaveMeal(repository),
                deleteMeal: DeleteMeal(repository),
                mealsRepository: repository,
                findBestFoodMatch: FindBestFoodMatch(
                  context.read<NutritionRepository>(),
                ),
                // Only with the AI service: without it (tests) typed foods
                // keep the closest catalog match.
                estimateFoodNutrition: foodEstimateRemoteDataSource == null
                    ? null
                    : EstimateFoodNutrition(
                        context.read<FoodEstimateRepository>(),
                      ),
              )..add(const MealsStarted());
            },
          ),
          BlocProvider(
            create: (context) {
              final scans = context.read<MealScanRepository>();
              return MealScanBloc(
                pickMealPhoto: PickMealPhoto(context.read<MealPhotoPicker>()),
                analyzeMealPhoto: AnalyzeMealPhoto(scans),
                getConsent: GetMealPhotoConsent(scans),
                setConsent: SetMealPhotoConsent(scans),
              );
            },
          ),
          BlocProvider(
            create: (context) {
              final repository = context.read<NutritionRepository>();
              return FoodCatalogBloc(
                searchFoods: SearchFoods(repository),
                getFavoriteFoods: GetFavoriteFoods(repository),
                toggleFavoriteFood: ToggleFavoriteFood(repository),
                repository: repository,
              );
            },
          ),
          // Typed food names (custom favorites, custom foods) checked with
          // the AI service; without it (tests) names stay as typed.
          BlocProvider(
            create: (context) => FoodCheckCubit(
              estimateFoodNutrition: foodEstimateRemoteDataSource == null
                  ? null
                  : EstimateFoodNutrition(
                      context.read<FoodEstimateRepository>(),
                    ),
            ),
          ),
          BlocProvider(
            create: (context) {
              final repository = context.read<RecommendationsRepository>();
              return RecommendationsBloc(
                getRecommendedRecipes: GetRecommendedRecipes(repository),
                getRecipeDetails: GetRecipeDetails(repository),
                searchRecipes: SearchRecipes(repository),
                toggleSaveRecipe: ToggleSaveRecipe(repository),
                getSavedRecipes: GetSavedRecipes(repository),
                repository: repository,
              )..add(const RecommendationsStarted());
            },
          ),
          BlocProvider(
            create: (context) {
              final repository = context.read<MealPlanRepository>();
              return MealPlanBloc(
                getMealPlan: GetMealPlan(repository),
                generateAiMealPlan: GenerateAiMealPlan(repository),
                cycleAlternativeMeal: CycleAlternativeMeal(repository),
                approveMealPlan: ApproveMealPlan(repository),
                copyMealPlanDay: CopyMealPlanDay(repository),
                addMealToPlan: AddMealToPlan(repository),
                repository: repository,
              )..add(const MealPlanStarted());
            },
          ),
          BlocProvider(
            create: (context) {
              final repository = context.read<ProgressRepository>();
              return ProgressBloc(
                getProgressSnapshot: GetProgressSnapshot(repository),
                repository: repository,
              )..add(const ProgressStarted());
            },
          ),
          BlocProvider(
            create: (context) {
              final repository = context.read<ProfileRepository>();
              return ProfileBloc(
                getSettings: GetProfileSettings(repository),
                saveSettings: SaveProfileSettings(repository),
                exportUserData: ExportUserData(repository),
                clearUserData: ClearUserData(repository),
                deleteAccount: DeleteAccount(
                  authRepository: context.read<AuthRepository>(),
                  profileRepository: repository,
                ),
                repository: repository,
              )..add(const ProfileStarted());
            },
          ),
          BlocProvider(
            create: (context) {
              final photos = context.read<ProfilePhotoRepository>();
              return ProfileIdentityBloc(
                getPhoto: GetProfilePhoto(photos),
                choosePhoto: ChooseProfilePhoto(photos),
                removePhoto: RemoveProfilePhoto(photos),
                updateName: UpdateDisplayName(context.read<AuthRepository>()),
                photoChanges: photos.changes,
              )..add(const ProfileIdentityStarted());
            },
          ),
          BlocProvider(
            create: (context) {
              final repository = context.read<AiAssistantRepository>();
              return AiAssistantBloc(
                getHistory: GetAiChatHistory(repository),
                sendMessage: SendAiMessage(repository),
                clearHistory: ClearAiChatHistory(repository),
                repository: repository,
              )..add(const AiAssistantStarted());
            },
          ),
        ],
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          title: 'NutriVision',
          theme: AppTheme.light,
          routerConfig: AppRouter.router,
          builder: (context, child) => DayChangeWatcher(
            // "Today" totals load once; reload them on a new day.
            onDayChanged: () {
              context.read<HomeBloc>().add(const HomeDashboardRequested());
              context.read<WaterBloc>().add(const WaterTrackerStarted());
            },
            child: AuthSessionGuard(
              router: AppRouter.router,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared access point for the app-level observer configuration.
///
/// The observer is installed from [main] so tests can replace it when needed.
final appBlocObserver = AppBlocObserver();
