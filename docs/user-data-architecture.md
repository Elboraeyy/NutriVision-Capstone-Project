# NutriVision User Data Architecture

Status: approved by the project owner on 2026-12-01 (Phase 0). This document
is the specification for storing, syncing, and deleting per-user data. Each
phase below is implemented and committed separately, only after the owner
approves it. Until a phase lands, the current code keeps its existing
behavior (all per-user data except `users/{uid}` is local).

Read with [`AGENTS.md`](../AGENTS.md) and [`ARCHITECTURE.md`](../ARCHITECTURE.md).

## 1. Decisions

| Area | Decision |
| --- | --- |
| Identity | Firebase Authentication owns accounts; the Firebase UID is the user id. |
| User data | Cloud Firestore under `users/{uid}` is the source of truth for profile, onboarding, nutrition goals, dietary preferences, allergies, saved recipes, favorite foods, meal logs, meal plans, water history, and user settings. |
| Recipe catalog | Supabase stays the shared, read-only catalog (meals, ingredients, preparation steps, categories/tags, images). It is never copied to Firestore, and no user data is written to Supabase. |
| AI chat | History is local only, scoped by UID, never uploaded, and deleted with the account. Each question is sent to the AI proxy to be answered (Gemini through a Supabase Edge Function that stores nothing); see [`docs/ai-assistant-architecture.md`](ai-assistant-architecture.md). |
| Migration | Fresh start: existing local data is not uploaded. Obsolete local keys are removed once, after every feature runs on Firestore (section 10). |
| Preferences | Unified: one Firestore document holds onboarding and syncable settings. Device facts such as `pushPermissionStatus` stay local. |
| Account deletion | Client-side only: Firestore and local data first, the Firebase Auth user last; resumable and safe to retry. |

Resolved design choices (D1–D12):

- **D1** `users/{uid}.preferences` is frozen: it stays the `{}` written once
  by `UserProfileDocument` and is never read. Preferences live in
  `users/{uid}/preferences/current`.
- **D2** Two different "favorite foods" stay separate:
  `OnboardingProfile.favoriteFoods` (preference choices from onboarding) and
  the favorite food-catalog ids of `NutritionRepository`.
- **D3** Wiring per feature is listed in section 6.
- **D4** First launch on a new device while offline with an empty cache shows
  a retry state instead of onboarding, so a completed remote profile is never
  overwritten.
- **D5** Sign-out waits for pending Firestore writes with a timeout and warns
  with `AppToast.warning` when some data has not synced. Clearing the
  Firestore cache on sign-out needs a technical spike before it is adopted.
  Phase 3 implemented the wait (`FirebaseAuthRepository` takes
  `waitForPendingWrites`, 3 s timeout, errors ignored). The warning is
  implemented: `AuthRepository.lastSignOutLeftUnsyncedChanges` and
  `AuthSessionBloc.unsyncedChangesMessage`, shown as `AppToast.warning` by the
  sign-in screen after signing out.
- **D6** `pushPermissionStatus` moves to a device-wide local key
  (`device.push_permission_status`).
- **D7** Local cleanup runs once, after every feature moved to Firestore
  (implemented after Phase 6: `FirestoreFreshStartCleanup`).
- **D8** `NutritionRepository` gains a favorite-change stream only if Phase 3
  shows the UI needs live updates; otherwise its contract stays unchanged.
  Added on 2026-12-01 (`favoriteFoodsChanges`, owner request; see the
  Phase 3 notes).
- **D9** Firestore offline persistence is configured explicitly in
  `lib/main.dart` (on by default on Android/iOS; must be enabled on web).
- **D10** Meal logs: a live listener covers the last 35 days; older ranges are
  queried on demand.
- **D11** Re-authentication: password for email accounts, Google sign-in for
  Google accounts.
- **D12** The owner deploys `firestore.rules` manually after Phases 2 and 7,
  before the release that needs them. Agents never deploy rules.

## 2. System overview

```text
┌──────────────────────────── Flutter app ─────────────────────────────┐
│ Presentation  Screens/Widgets → Blocs/Cubits                          │
│ Domain        Use cases → repository contracts (mostly unchanged)     │
│ Data          Repository implementations, scoped by the current UID   │
│                 │                 │                     │             │
│        Firestore data sources  Supabase data source  LocalKeyValueStore│
└──────────┬──────────────────────┬─────────────────────┬──────────────┘
           ▼                      ▼                     ▼
 Firebase Auth + Firestore    Supabase (read-only)   SharedPreferences
 users/{uid}/…                catalog tables         AI chat, device and
 (built-in offline cache)                            auth keys, migration flags
```

## 3. Firestore data model

```text
users/{uid}                                  existing profile document
users/{uid}/preferences/current              unified preferences (one doc)
users/{uid}/savedRecipes/{recipeId}
users/{uid}/favoriteFoods/{foodId}
users/{uid}/mealLogs/{mealId}
users/{uid}/mealPlans/{yyyy-MM-dd}
users/{uid}/waterDays/{yyyy-MM-dd}
```

Subcollections keep every document far below the 1 MB limit, avoid
cross-device overwrites of unrelated items, allow range queries, and let the
rules validate each kind of data separately.

Conventions: **R** required, **O** optional. *server* fields are written with
`FieldValue.serverTimestamp()` and the rules require `== request.time`.
Dates used as ids are the device's local date in `yyyy-MM-dd`.

### `users/{uid}` (unchanged)

Fields match `UserProfileDocument.allowedFields`
(`lib/features/auth/data/models/user_profile_document.dart`):

| Field | Type | R/O | Notes |
| --- | --- | --- | --- |
| uid | string | R | `== {uid}` |
| email | string | R | `== request.auth.token.email` |
| fullName | string | O | ≤ 100 |
| photoUrl | string | O | ≤ 2048 |
| createdAt | timestamp | R | server, write-once |
| updatedAt | timestamp | R | server |
| preferences | map | O | frozen `{}` (D1) |
| termsAcceptedAt | timestamp | O | server, write-once |

### `users/{uid}/preferences/current`

Document id is the constant `current`.

| Field | Type | R/O | Source / limits |
| --- | --- | --- | --- |
| schemaVersion | int | R | `1` |
| onboarding | map | O until the onboarding feature first writes it | `OnboardingProfile.toJson()` |
| onboarding.goal, gender, activityLevel | string? | O | ≤ 100 |
| onboarding.age | int? | O | 1–150 (rules); the app checks 13–110 |
| onboarding.heightCm | number? | O | 1–400 (rules); the app checks 90–250 |
| onboarding.weightKg | number? | O | 1–1000 (rules); the app checks 25–300 |
| onboarding.dietaryPreferences, favoriteFoods, excludedIngredients, allergies | list<string> | R (may be empty) | ≤ 50 items (rules); each ≤ 100 (data layer) |
| onboarding.noAllergies | bool | R | |
| onboarding.customTargets | map? | O | `NutritionTargets.toJson()`: calories 0–20000, macros 0–5000, waterMl 0–20000 (ints) |
| onboarding.isCompleted | bool | R | drives Splash routing |
| settings | map | O until the profile feature first writes it | `ProfileSettings.toJson()` without `pushPermissionStatus` |
| settings.mealReminders, waterReminders, weeklyInsights, shareAnonymousAnalytics, allowAiContext | bool | R | |
| settings.reminderHour | int | R | 0–23 |
| settings.reminderMinute | int | R | 0–59 |
| settings.mealScheduleLabel, waterScheduleLabel, reminderSound, quietHoursLabel | string? | O | ≤ 100 |
| updatedAt | timestamp | R | server |

Only the inputs of nutrition goals are stored (body metrics and
`customTargets`); `effectiveTargets` is computed on the device by
`NutritionTargetCalculator`, so there is one source of truth.

Each feature replaces only its own section:
`SetOptions(mergeFields: ['onboarding', 'updatedAt', 'schemaVersion'])` for
onboarding and `['settings', 'updatedAt', 'schemaVersion']` for settings.
Because each feature writes its section first on its own, the rules accept a
document with either section absent and validate a section whenever it is
present.

Rules ranges are sanity limits, wider than the app's input checks. The data
layer must validate values (and list item lengths, which rules cannot check)
before writing, because a write rejected by the rules after going offline is
lost. Note for Phase 4: the Goals & Preferences screen parses age, height, and
weight without range checks
(`lib/features/profile/presentation/screens/goals_preferences_screen.dart`).

### `users/{uid}/savedRecipes/{recipeId}`

Document id is `Recipe.id`, which equals the Supabase `meals.id`.

| Field | Type | R/O |
| --- | --- | --- |
| recipeId | string | R, `== docId` |
| savedAt | timestamp | R, server; saved lists are ordered by it |

### `users/{uid}/favoriteFoods/{foodId}`

Document id is the food id in `InMemoryNutritionRepository.catalog`.

| Field | Type | R/O |
| --- | --- | --- |
| foodId | string | R, `== docId` |
| createdAt | timestamp | R, server |

### `users/{uid}/mealLogs/{mealId}`

Document id is the existing `LoggedMeal.id` (created as
`'meal-<microseconds>'` by `MealsBloc`), validated against
`^[A-Za-z0-9._~-]{1,128}$`.

| Field | Type | R/O |
| --- | --- | --- |
| id | string | R, `== docId` |
| name, category, timeLabel, servingLabel | string | R, ≤ 200 |
| imageUrl | string | R, may be empty, ≤ 2048 |
| nutrition | map {calories: int, protein: string, carbs: string, fat: string} | R |
| foods | list<map> (`MealFoodItem.toJson()`) | R, ≤ 50 |
| isEaten | bool | R |
| loggedAt | timestamp | R, the user's chosen time (stored as a timestamp, not an ISO string) |
| recipeId | string? | O, Supabase meal id |
| plannedMealId | string? | O, a meal id inside a meal plan |
| createdAt | timestamp | R, server, write-once |
| updatedAt | timestamp | R, server |

A new meal is written with a full `set` that includes `createdAt` and
`updatedAt` (server time). An edit merges the fields without `createdAt`, so
the stored value is kept; the rules reject any change to it. If the meal was
deleted on another device, that edit becomes a create without `createdAt`
and is rejected instead of restoring the meal. Nutrition values: calories
0–20000; protein, carbs, fat strings ≤ 50.

### `users/{uid}/mealPlans/{yyyy-MM-dd}`

| Field | Type | R/O |
| --- | --- | --- |
| date | string | R, `== docId` |
| meals | list<map> (`PlannedMeal.toJson()`) | R, ≤ 12 |
| nutrition | map (`PlanNutrition.toJson()`) | R; calories 0–50000, macros 0–5000 (ints), note string? ≤ 500 |
| statusNote | string | R, ≤ 500 |
| updatedAt | timestamp | R, server |

`formattedDate` and `isToday` are not stored; the data-layer mapper derives
them when reading. The `DailyMealPlan` entity is unchanged.

### `users/{uid}/waterDays/{yyyy-MM-dd}`

| Field | Type | R/O |
| --- | --- | --- |
| date | string | R, `== docId` |
| consumedMl | int | R, 0–50000, added with `FieldValue.increment` (the rules check the resulting value) |
| goalMl | int | R, 1–20000, the goal for that day |
| updatedAt | timestamp | R, server |

### Relationships

```text
users/{uid} 1─1 preferences/current
users/{uid} 1─* savedRecipes   ── recipeId ──► Supabase meals.id
users/{uid} 1─* favoriteFoods  ── foodId ───► in-app food catalog
users/{uid} 1─* mealLogs       ── recipeId ──► Supabase meals.id
                               ── plannedMealId ──► mealPlans/{date}.meals[].id
users/{uid} 1─* mealPlans      ── meals[].recipeId ──► Supabase meals.id
users/{uid} 1─* waterDays      (goalMl from preferences.onboarding when the day starts)
```

References to missing catalog items are skipped when reading (as
`getSavedRecipes` already does). Meal logs keep a nutrition snapshot so
history stays stable when the catalog changes.

## 4. Data that stays local

| Key | Reason |
| --- | --- |
| `ai_chat_v1_{uid}` | AI chat is local only. |
| `u:{uid}:profile_photo_v1` | Profile photo (owner decision, 2026-12-04): no file storage backend is approved and a photo does not fit `photoUrl` (2,048 characters), so it stays on this device (a reduced JPEG, at most 600 KB) and does not follow the account to another device. Account deletion removes it. |
| `auth.seen_welcome`, `auth.pending_terms_uid`, `auth.pending_terms_new`, `auth.pending_profile_sync_v1` | Device auth state. |
| `migrations.*` | One-time migration flags. |
| `device.push_permission_status` | OS permission of this device (D6). |
| Firestore cache | Managed by the SDK. |

After sign-out (owner decision, 2026-12-01):

- The AI chat of the account stays on the device under its own UID, so the
  same account finds it again after signing in here. Another account never
  reads it (`UserScopeGate`), and account deletion removes it.
- The Firestore cache stays as managed by the SDK; it also holds the queue
  of the account's unsent writes (section 7).
- Android backups are off (`android:allowBackup="false"` in
  `android/app/src/main/AndroidManifest.xml`): none of this local data is
  copied to cloud backups or restored on another device, which gets the
  user's data from Firestore after sign-in. iOS still includes the app's
  data in iCloud/device backups; excluding it needs native code and is a
  known limit (section 12).

## 5. Data that stays in Supabase

The catalog tables read by `MealDto.selectQuery`
(`lib/features/recommendations/data/models/meal_dto.dart`): meals,
ingredients, preparation steps, tags, and meal tags, with image URLs. Access is
read-only through `SupabaseMealCatalogRemoteDataSource`.

## 6. Clean Architecture integration

The pattern already used for authentication and the catalog applies:
`NutriVisionApp` accepts optional implementations, `lib/main.dart` passes the
Firestore ones, and tests keep the in-memory defaults without new packages.

Per feature, the data layer gains:

- `data/models/<x>_document.dart`: DTO with validation and Firestore mapping.
- `data/datasources/<x>_remote_data_source.dart`: abstract interface plus a
  Firestore implementation.

Wiring (D3):

| Feature | Approach | Reason |
| --- | --- | --- |
| Saved recipes | Inject a data source into `InMemoryRecommendationsRepository` (also built by `SupabaseRecommendationsRepository`) | Catalog and recommendation logic stays in one place. |
| Favorite foods | Inject a data source into `InMemoryNutritionRepository` | The static food catalog stays as it is. |
| Onboarding, settings | Inject a data source into each existing repository | Reload and stream logic stays. |
| Meal plans | Inject a data source into `InMemoryMealPlanRepository` | Its generation logic must not be duplicated. |
| Meal logs | New `FirestoreMealsRepository` | Simple contract; the current repository persists the whole list at once. |
| Water | Firestore data source passed to the existing `WaterRepositoryImpl` | A data source abstraction already exists. |

Existing class names are kept (no renames), even where `InMemory…` becomes
inaccurate.

Domain contract changes, only where unavoidable:

1. `AuthRepository`: `deleteAccount()` and re-authentication;
   `AuthErrorCode.requiresRecentLogin` (Phase 7).
2. `ProfileRepository`: `deleteAllUserData()` (Phase 7).
3. New use case `lib/features/profile/domain/usecases/delete_account.dart`
   (Phase 7).
4. `OnboardingRepository.isProfileAvailable` (Phase 4, D4).

Entities do not change; presentation-only fields are handled in DTOs.

### Data flow example (saving a recipe)

```text
UI → RecommendationsBloc (event) → ToggleSaveRecipe (use case)
  → RecommendationsRepository.toggleSaveRecipe(id)   [contract unchanged]
  → SavedRecipesRemoteDataSource → Firestore (cache now, server later)
Firestore snapshots() → repository cache → changes stream → Bloc → UI
Other devices receive the same snapshot and update live.
```

### Account switching

On `AuthRepository.userChanges`, a repository cancels the previous UID's
listeners, increments a session generation, clears its cache, and subscribes
to `users/{newUid}/…`. Results from an older generation are discarded and
every write uses the scope captured when the operation started. Phase 1
applies the same rule to the current local storage.

## 7. Offline and conflicts

- Writes apply to the local cache immediately and sync later; ordinary saves
  do not wait for the server.

| Data | Conflict strategy |
| --- | --- |
| preferences | Last write wins per section (`onboarding`, `settings`). |
| savedRecipes, favoriteFoods | Document exists or not; toggles are idempotent and converge. |
| mealLogs | Last write wins per meal; saves use a full `set`, so an offline edit can restore a meal deleted elsewhere (accepted). |
| waterDays | `FieldValue.increment` merges additions from several devices; reset uses `set`. |
| mealPlans | Last write wins per day document (transactions do not work offline). |

- New device, offline, empty cache: "unknown" is distinguished from "no
  document"; Splash shows a retry state (D4).
- Sign-out with pending writes: `waitForPendingWrites()` with a timeout, then
  a warning (D5). Firestore keeps unsent writes in a queue per account on the
  device and sends them the next time that account signs in here; they are
  never sent with another account's token.

## 8. Security rules design

Implemented in Phase 2 in [`firestore.rules`](../firestore.rules); the outline
below shows the shape.

```text
match /users/{userId} {
  function isOwner() { return request.auth != null && request.auth.uid == userId; }
  // existing profile rules unchanged; delete becomes isOwner() in Phase 7

  match /preferences/{docId} {
    allow get: if isOwner() && docId == 'current';
    allow create, update: if isOwner() && docId == 'current'
      && validPreferences(request.resource.data);
    allow delete: if isOwner();
  }
  match /savedRecipes/{recipeId} {
    allow get, list: if isOwner();
    allow create: if isOwner() && validId(recipeId)
      && request.resource.data.keys().hasOnly(['recipeId', 'savedAt'])
      && request.resource.data.recipeId == recipeId
      && request.resource.data.savedAt == request.time;
    allow update: if false;
    allow delete: if isOwner();
  }
  // favoriteFoods: same pattern. mealLogs, mealPlans, waterDays: owner-only
  // get/list/create/update/delete with hasOnly field lists, type and size
  // checks, updatedAt == request.time, write-once createdAt (mealLogs), and
  // docId == date where applicable.
}
match /{document=**} { allow read, write: if false; }
```

Principles:

1. Subcollection rules never call `exists()` on the parent document, so
   deletion order and retries do not matter and no extra reads are billed.
2. `list` stays denied on `users`; owners may list their own subcollections.
3. Each phase that adds a DTO adds a test comparing the DTO's fields with the
   rule's field list, like the existing `allowedFields` test.
4. No composite indexes are needed.
5. Rules tests: `test/firestore_rules/users_rules.test.mjs` (profile) and
   `test/firestore_rules/user_data_rules.test.mjs` (subcollections), using Node
   fetch against the emulator and no npm packages. Run them with
   `--test-concurrency=1`, because each file clears the emulator.
6. Rules check list sizes but not each element (rules have no loops), and
   cannot cap the number of documents.
7. Collection group queries and any other path under `users/{uid}` (for
   example AI chat) stay denied.

## 9. Account deletion (client-side)

```text
1. Explicit confirmation → ProfileBloc: DeleteAccountRequested
2. Require connectivity; offline → AppToast.error, nothing is deleted
3. Re-authenticate before deleting anything (D11), opening the recent-login window
4. Local marker: account.pending_deletion_uid = uid
5. UserProfileSync.pause() + discard(uid)   (the queue must not recreate users/{uid})
6. Cancel the UID's snapshot listeners
7. For each subcollection in a fixed list
   [savedRecipes, favoriteFoods, mealLogs, mealPlans, waterDays]:
   server query (Source.server) → batch delete (≤ 500) → repeat until empty
8. Delete preferences/current, then users/{uid}
9. Delete local keys: ai_chat_v1_{uid} and any remaining u:{uid}:* / *_{uid}
10. Delete the Firebase Auth user (deleteCurrentAccount) and sign out of Google
11. Remove the marker → userChanges(null) → Welcome + AppToast.success
```

- Every step is idempotent. When the marker exists and the current user has
  that UID, the app resumes deletion on launch instead of routing to
  onboarding.
- `requires-recent-login` at step 10 (data already deleted): re-authenticate
  and retry step 10 only.
- Clients cannot list subcollections, so the names are a fixed list with a
  test that keeps it in sync with the rules.
- Known limit: another signed-in device (token valid up to about an hour, or
  queued offline writes) can recreate orphan documents after deletion. They
  are unreachable but stored; a full guarantee would need a server function,
  which is out of scope.

## 10. Local data cleanup (fresh start)

`FirestoreFreshStartCleanup` in `lib/core/storage/`, modeled on
`LegacyAccountDataCleanup`: runs once (`migrations.firestore_fresh_start_v1`),
never needs the network, is called from `lib/main.dart`, and never blocks
startup. It runs once every feature reads from Firestore (D7; implemented
after Phase 6). The notification permission is copied only when the device
key is not set yet.

| Removed (any scope: UID or `guest`) | Kept |
| --- | --- |
| `u:*:saved_recipes_v1`, `favorite_foods_v1_*` | `auth.*` |
| `u:*:onboarding_profile_v1`, `profile_settings_v1_*` (after copying `pushPermissionStatus` to `device.push_permission_status`) | `migrations.*` |
| `u:*:logged_meals_v1`, `u:*:water_tracker_consumed_ml`, `u:*:water_tracker_goal_ml`, `u:*:water_tracker_date` | `ai_chat_v1_*` |
| `meal_plans_v1_*` | `device.*` and any unknown key |

The list is an exact allowlist; `pushPermissionStatus` is the only value still
needed and is copied first.

## 11. Implementation phases

Every phase ends with `dart format .`, `flutter analyze`, `flutter test`,
`git diff --check`, and the gates in `agents/tests/quality-gates.md`. No new
packages: repository logic is tested with hand-written fake data sources; the
thin Firestore implementations are verified through the emulator and manual
device runs. Test plan: `agents/tests/features/user_data_sync.md`.

| Phase | Goal | Main files | Size |
| --- | --- | --- | --- |
| 0 | Documentation | this file, `CLAUDE.md`, `AGENTS.md`, `ARCHITECTURE.md`, `backend/README.md`, test plan | S |
| 1 | Local isolation and race fixes | `water_repository_impl.dart`; scope generation in the meals, recommendations, meal plan, AI assistant, profile, onboarding, nutrition repositories | M |
| 2 | Rules and emulator tests (owner deploys) | `firestore.rules`, `test/firestore_rules/user_data_rules.test.mjs` | M |
| 3 | Saved recipes, favorite foods | new data sources/models in `recommendations` and `nutrition`; their repositories; `app.dart`, `main.dart` | S–M |
| 4 | Unified preferences, onboarding | onboarding/profile data sources, `preferences_document.dart`; onboarding and profile repositories; `water_repository_impl.dart`; Splash/router for D4 | L |
| 5 | Meal logs, water | `firestore_meals_repository.dart`, meal log and water day data sources/models; `app.dart`, `main.dart` | L |
| 6 | Meal plans | meal plan data source/model; `in_memory_meal_plan_repository.dart` | M–L |
| 7 | Account deletion, export, cleanup | auth and profile contracts/data/use cases, `ProfileBloc`, privacy screen, `firestore.rules`, `firestore_fresh_start_cleanup.dart`, `main.dart` | L |

Phase gates: Phase 3 ships only after the Phase 2 rules are deployed; Phase 4
needs manual new-device checks (online and offline); Phase 5 depends on
Phase 4 (water goals); Phase 7 is last and enables the cleanup.

Phase 3 as implemented (the pattern for later phases):

- `SavedRecipesRemoteDataSource` and `FavoriteFoodsRemoteDataSource`
  (abstract + Firestore) with `SavedRecipeDocument` / `FavoriteFoodDocument`
  DTOs; the existing repositories take them as optional constructor
  arguments, and `NutriVisionApp` receives them from `lib/main.dart`.
- Repositories follow `snapshots()` of the signed-in account only (replaced on
  account changes, results for a previous account ignored) and wait for the
  first list, at most 10 s, before answering.
- Writes update memory at once and are not awaited: Firestore confirms them
  when online and rolls back a rejected write, which the subscription then
  shows. Without a signed-in account, saves stay in memory.
- `snapshots()` cannot estimate pending server timestamps, so saved recipes
  are ordered on the device: an unconfirmed save counts as the newest.
- Firestore persistence is set explicitly in `lib/main.dart` (D9).
- Favorite foods (D8, updated 2026-12-01): `NutritionRepository` gained
  `favoriteFoodsChanges`, which emits after this device's toggles and after
  another device's changes (this device's own write coming back unchanged
  is not announced again). Add Food reads favorites through
  `FoodCatalogBloc`, so a star changed on another device shows while the
  screen is open. This came with the owner-approved repair of deferred
  violation 1 (Add Food read the repository directly).

Phase 4 as implemented:

- `OnboardingRemoteDataSource` and `ProfileSettingsRemoteDataSource`
  (abstract + Firestore), each writing only its own section of
  `preferences/current` with `mergeFields`; `OnboardingPreferencesSection`
  and `SettingsPreferencesSection` bring values within the rules before
  writing (text cut to 100, lists to 50 items of ≤ 100, out-of-range body
  metrics left out, targets and reminder times clamped). Both features keep
  their own copies of the document path constants; a test checks they match.
- Domain contract change (D4): `OnboardingRepository.isProfileAvailable`.
  The onboarding subscription uses metadata changes and treats an empty
  cache as "unknown" until the server confirms; after 8 s without an
  answer the profile is unavailable. `OnboardingState.profileUnavailable`
  makes Splash show "We couldn't load your profile" with "Try again"
  instead of onboarding (no navigation, failsafe included), and nothing is
  written over the remote profile meanwhile.
- `pushPermissionStatus` is stored on the device under
  `device.push_permission_status` and merged into `ProfileSettings` when
  read (D6); it is never written to Firestore.
- A later remote answer that only echoes this device's own write is not
  emitted again.
- Fix for the Phase 3 pattern as well: an answer arriving after the
  first-answer timeout is now applied (it used to be dropped until the next
  change).

Phase 5 as implemented:

- `MealLogsRemoteDataSource` (abstract + Firestore) with `MealLogDocument`,
  injected into the existing `InMemoryMealsRepository` (instead of the
  separate `FirestoreMealsRepository` named in section 6, to keep one place
  for the meals logic). The repository follows the last 35 days live (D10);
  `getRecentMeals` returns that window, and `getMealsForDate`,
  `getMealsInRange`, and `getMealById` read older dates from Firestore (5 s
  limit, falling back to the followed list). A new meal is a full `set` with
  `createdAt`; an edit merges without it; a meal older than the window is
  looked up first to tell the two apart.
- `FirestoreWaterDataSource` implements the existing `WaterLocalDataSource`
  interface (the name predates Firestore), so `WaterRepositoryImpl` and its
  per-operation account handling are unchanged. One document per day keeps
  that day's total and goal; additions use `FieldValue.increment`; the goal
  is always written so an addition can create the day; an addition over the
  rules' daily limit (50 L) is ignored; reads use the server and fall back to
  the cache (which includes unsent writes).
- Live water (follow-up, 2026-12-01): `WaterLocalDataSource.watchDay`
  follows today's document of the signed-in account (`snapshots()`, skipping
  this device's unsent writes and unchanged values). `WaterRepositoryImpl`
  follows the day its last read or write returned, changes to the new day
  after midnight on the next read, stops on account changes, and announces a
  server value that differs from the last known one on `changes`, which
  `WaterBloc` and Home already reload from. The device-only data source never
  emits.
- `lib/main.dart` passes both to `NutriVisionApp`.

Phase 6 (and the rest of Phase 1) as implemented:

- `InMemoryAiAssistantRepository` and `InMemoryMealPlanRepository` use
  `UserScopeGate`. An AI reply or a plan change started for one account is
  never applied to another: if the account changes meanwhile, the operation
  throws (the AI question is kept in the first account's history).
- `MealPlansRemoteDataSource` (abstract + Firestore) with
  `MealPlanDocument`, injected into `InMemoryMealPlanRepository`: all day
  plans are followed live; changed days are written as whole documents in
  one batch, not awaited. `formattedDate` and `isToday` are derived when
  reading. The plan generation logic is unchanged.

Phase 7 part B as implemented: Privacy & data management shows "Delete
account" below "Clear food & water logs" (owner decision), with the same
inline confirmation. A password account then enters its password in a
dialog; a Google account chooses itself again. `ProfileBloc` runs
`DeleteAccount` (`ProfileAccountDeletionRequested`, `isDeletingAccount`) and
reports failures with `AppToast.error`. When the account is deleted,
`AuthSessionBloc` reports `AuthSignOutReason.accountDeleted` (from
`AuthRepository.lastSessionEndWasAccountDeletion`) and `AuthSessionGuard`
opens Welcome with a success toast. The clear-logs texts now say "water
history", matching what it deletes.

Phase 7 part A as implemented:

- `AuthRepository`: `reauthMethod` (`ReauthMethod.password` / `google`),
  `reauthenticate({password})`, `prepareAccountDeletion()` (pauses and
  discards queued profile writes so `users/{uid}` is not recreated), and
  `deleteAccount()` (deletes the Authentication account, clears its local
  auth state, signs out of Google). `AuthErrorCode.requiresRecentLogin` is
  mapped from `requires-recent-login`.
- `ProfileRepository`: `deleteAllUserData()` (records
  `account.pending_deletion_uid`, deletes the cloud data through
  `AccountDataRemoteDataSource`, then the account's device keys through
  `AccountLocalData`), `pendingAccountDeletion()`, and
  `clearPendingAccountDeletion()`. `exportUserData()` now adds `cloudData`
  (every document under `users/{uid}`, timestamps as ISO strings), `aiChat`,
  and `mealPlansOnDevice`; the earlier summary keys are unchanged.
- `FirestoreAccountDataRemoteDataSource` deletes each subcollection in
  batches of 400 from server reads, then `users/{uid}` last, with a 20 s limit
  per step (offline fails instead of waiting); its subcollection list is
  checked against the rules.
- Use case `DeleteAccount`: re-authenticate → prepare → delete data → delete
  account → clear the pending marker. A failure keeps the account and can be
  retried.
- Rules: the owner may delete `users/{uid}` (deployed by the owner).
- "Delete logs" (`ProfileRepository.clearAllUserLogs`) deletes every meal log
  and water day of a signed-in account in Firestore
  (`AccountDataRemoteDataSource.deleteLogs`), not only the 35-day window the
  app follows; it throws when offline. Without a remote source it deletes
  the meals on the device as before.

## 12. Known risks

- Orphan documents written by another device after account deletion
  (section 9).
- `UserProfileSync` recreating `users/{uid}` if not discarded before deletion.
- Changes made offline wait on the device until their account signs in
  there again while online (D5 warns about it); if that never happens, they
  are not synced.
- Health data remaining on the device after sign-out (Firestore cache, AI
  chat; section 4). Android backups are off; iOS backups still include it.
  Clearing the Firestore cache on sign-out, only when every write has
  synced, still needs the technical spike named in D5.
- Onboarding overwrite from an offline new device (D4).
- Rules cannot cap document counts; monitor usage.
- Meal plans used built-in template meals that were not in the recipe
  catalog. Fixed on 2026-12-02: the templates are removed. Every planned meal,
  default day, AI draft, or alternative, is a catalog recipe chosen by
  `CatalogPlanBuilder` (allergy-safe; since 2026-12-03 the day is chosen as one
  combination closest to the calorie, protein, carbs, and fat targets).
  Without a reachable catalog a day is empty, a draft fails with the usual
  error, and no alternative is offered; nothing is made up. Plans saved
  earlier keep their stored meals until the day is regenerated or edited.
