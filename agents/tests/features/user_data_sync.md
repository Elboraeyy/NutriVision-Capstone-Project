# User Data Sync Test Plan

## Scope

Per-user data in Cloud Firestore under `users/{uid}`, AI chat kept local,
fresh-start cleanup, and client-side account deletion, as specified in
[`docs/user-data-architecture.md`](../../../docs/user-data-architecture.md).
The Supabase recipe catalog is unchanged and out of scope.

Owner decisions (2026-12-01): Firestore is the source of truth for profile,
onboarding, goals, preferences, allergies, saved recipes, favorite foods,
meal logs, meal plans, water history, and settings; AI chat stays local;
fresh start (no upload of local data); unified preferences; client-side
account deletion; resolved choices D1–D12 in the specification.

Each phase adds its executable tests and updates the status below.

## Status

| Phase | Status |
| --- | --- |
| 0 Documentation | Done |
| 1 Local isolation and race fixes | Done: meals, saved recipes, profile settings, onboarding, water, AI chat, meal plans. Favorite foods already capture the scope per operation. |
| 2 Rules and emulator tests | Done; deployed to `nutrivision-apk` by the owner on 2026-12-01 |
| 3 Saved recipes, favorite foods | Done; manual two-device check passed (owner, 2026-12-01) |
| 4 Unified preferences, onboarding | Done; manual new-device check passed (owner, 2026-12-01) |
| 5 Meal logs, water | Done; manual two-device and offline checks passed (owner, 2026-12-01) |
| 6 Meal plans | Done; manual two-device check passed (owner, 2026-12-01) |
| 7 Account deletion, export, cleanup | Done in code and tests: part A (auth, data layer, `DeleteAccount`, full export, rules), part B ("Delete account" below "Clear food & water logs" in Privacy & data management, as the owner decided), local cleanup (D7), and the sign-out warning (D5). Manual check passed (owner, 2026-12-01). |

## Verification Cases

### Isolation (Phase 1 onward)

1. Signing in as A, writing data, then switching to B while a reload is in
   flight never writes A's data under B's scope, and B never sees A's data.
2. The water goal applied after an account switch belongs to the new account.
3. Results of a reload from a previous session generation are discarded.

Executable tests: `test/features/user_data_isolation_test.dart`
(`UserScopeGate` in `lib/core/storage/user_scope_gate.dart`; a store whose
reads can be held reproduces the account switch). Against the pre-Phase-1
code, the meals, saved recipes, onboarding, and water cases fail; the profile
settings case guards against regressions. Water operations fix their account
(id, session generation, storage scope) when they start; the "water operation
interrupted by an account switch" cases switch accounts exactly between the
goal read and the goal write, during an add, and before a queued profile
event is delivered, and fail against the earlier Phase 1 water repository.

### Security rules (Phase 2)

4. Owners can read and write their own documents; other users and signed-out
   clients cannot, for every subcollection.
5. Extra fields, wrong types, oversized values, invalid ids, `docId`
   mismatches, client-set timestamps, and changed write-once fields are
   rejected.
6. Owners can list and delete their own subcollection documents; listing
   `users` stays denied.
7. Each rule's field list matches its DTO (like the existing `allowedFields`
   test); existing `users_rules.test.mjs` cases still pass.

Executable tests: `test/firestore_rules/user_data_rules.test.mjs` (20 cases:
P1–P6 preferences, S1–S3 saved recipes, F1 favorite foods, M1–M3 meal logs,
MP1–MP2 meal plans, W1–W2 water days, X1–X3 collection group queries, no
dependency on the profile document, closed paths such as AI chat). Run both
rules files in one emulator session:

```text
firebase emulators:exec --only firestore --project demo-nutrivision \
  "node --test --test-concurrency=1 test/firestore_rules/users_rules.test.mjs test/firestore_rules/user_data_rules.test.mjs"
```

Result (2026-12-01): 34/34 pass. Against the previous rules 15 of the 20 new
cases fail (every allowed write was denied), and against owner-only rules
without validation 10 fail (every schema case), so the cases depend on the
new rules. Case 7 (DTO comparison) is added with each DTO in Phases 3–6.

### Sync features (Phases 3–6)

8. A change on device 1 appears on device 2 without a restart; a second
   account never sees it.
9. Writes made offline appear immediately and sync after reconnecting.
10. Saved recipes are ordered by `savedAt`; recipes missing from the catalog
    are skipped.
11. Onboarding and settings writes never overwrite each other's section;
    `pushPermissionStatus` is never written to Firestore.
12. A new device with a completed remote profile opens Home; offline with an
    empty cache it shows a retry state, not onboarding.
13. Water additions from two devices on the same day add up; each day keeps
    its own goal.
14. Meal plans derive `isToday` and `formattedDate` when read; logging a
    planned meal still links `plannedMealId`.
15. Signing out with pending writes waits briefly and warns when data has not
    synced.

Phase 3 executable tests: `test/features/user_data_remote_sync_test.dart`
(saved recipes and favorite foods with Firestore-like fakes: writes go to the
signed-in account and not the device, account isolation, a change from
another device, updates for a previous account ignored, offline saves shown at
once, rejected writes rolled back, signed-out saves in memory only, an account
switch during a favorite toggle writes nothing, the Supabase repository uses
the same remote list, and document fields equal the rules' field lists) and
`test/features/firebase_auth_test.dart` ("pending writes on sign-out": the
wait runs before signing out, a timeout or failure still signs out). Case 15
is covered without the warning: the `AppToast` waits until the owner's local
changes to `sign_out_dialog.dart` are committed.

Phase 4 executable tests: `test/features/user_preferences_sync_test.dart`
(onboarding and settings sections: writes go to the signed-in account and
not the device, a profile saved on another device opens as finished, a new
account starts onboarding, offline with an empty cache the profile is
unavailable and nothing overwrites the server until it answers, account
isolation, edits from another device, no duplicate emission of this device's
own write, signed-out memory only, `OnboardingBloc` reports an unavailable
profile, values brought within the rules, a stored section reads back
unchanged, `pushPermissionStatus` stays on the device and is shared by
accounts, and section fields equal the rules' lists) and
`test/features/firebase_auth_test.dart` (Splash: a new device opens Home with
the profile saved elsewhere; a new offline device shows "We couldn't load
your profile" with "Try again" instead of onboarding, then opens Home once
online). Shared fakes: `test/features/fakes/preferences_remote_fakes.dart`.
`test/features/user_data_remote_sync_test.dart` adds "the first list after a
slow start is applied" (a fix made in Phase 4: an answer arriving after the
first-answer timeout used to be dropped).

Phase 5 executable tests: `test/features/meal_logs_sync_test.dart` (a new
meal goes to the signed-in account and not the device, editing a recent meal
keeps `createdAt`, editing a meal older than the 35-day window looks it up
first, older dates and meals are read from Firestore, offline older dates fall
back to the recent list, account isolation, a meal from another device
appears, updates for a previous account are ignored, the first list after a
slow start is applied, deletes, signed-out memory only, meal and water
documents match the rules' field lists and limits, and a stored meal reads
back unchanged). Live water: `test/features/water_live_sync_test.dart`
(water or a goal changed on another device updates the open Water screen;
the server confirming this device's write reloads nothing; after an account
switch only the new account is followed; a new day follows that day's
document; device-only storage never emits). Against the previous repository
the four update and following cases fail; the confirmation case guards
against extra reloads. The Firestore water data source
(`FirestoreWaterDataSource`) has no unit tests (it needs Firestore); its
increments, per-day goal, daily limit, and offline reads are covered by the
manual checks, and the repository's account-switch handling by
`user_data_isolation_test.dart`.

### Deletion, export, cleanup (Phase 7)

16. After deletion no document remains under `users/{uid}` and no local key
    for the UID remains (including AI chat); the Auth user is deleted last.
17. `requires-recent-login`, offline, and interrupted runs are handled; an
    interrupted deletion resumes on the next launch instead of opening
    onboarding.
18. `UserProfileSync` does not recreate `users/{uid}` after deletion.
19. Export includes every synced collection and the local AI chat.
20. The fresh-start cleanup removes exactly the listed keys, once, after
    copying `pushPermissionStatus`; `auth.*`, `migrations.*`, `ai_chat_v1_*`,
    `device.*`, and unknown keys are kept.

Phase 7 part A executable tests: `test/features/account_deletion_test.dart`
(`DeleteAccount` deletes the cloud data, then this device's data for the
account only, then the account; a wrong password deletes nothing; offline the
account is kept, the deletion stays pending, and a retry finishes it; the
full export includes the cloud data and the device-only AI chat; the device
keys of one account; the deleted subcollections equal the ones in the rules,
each owner-deletable) and `test/features/firebase_auth_test.dart` ("account
deletion": the confirmation method follows the provider; password and Google
re-authentication; deleting ends the session; `requires-recent-login` keeps
the account; `DeleteAccount` with a failed last step leaves the data deleted
and the deletion pending, and finishes on retry). Rules: test 07 of
`users_rules.test.mjs` now checks that only the owner deletes `users/{uid}`
(34/34 in the emulator). Case 17's resume on launch and case 18 in the UI
are part B; `UserProfileSync` is discarded by `prepareAccountDeletion()`.
Phase 1 (AI chat, meal plans) and Phase 6 executable tests:
`test/features/meal_plans_sync_test.dart` (an account switch while a meal is
added to a plan or an AI reply is prepared writes nothing for the new account
and keeps the AI question in the first account's history; both fail against
the previous repositories. Meal plans in Firestore: approving goes to the
signed-in account and not the device, account isolation, a plan approved on
another device appears, the first plans after a slow start are applied,
signed-out memory only; the plan document matches the rules, does not store
`formattedDate`/`isToday`, stays within the limits, and reads back).

Meal plan recipe links: `test/features/meal_plan_catalog_links_test.dart`
(with a catalog lacking the sample recipes, today's plan, an AI draft, and
alternatives link only catalog recipes; templates found in the catalog stay
linked; an unreachable catalog still gives a plan and alternatives, without
links). Against the previous repository five cases fail; the "stay linked"
case guards against dropping valid links.

Phase 7 part B executable tests: `test/features/delete_account_flow_test.dart`
(`ProfileBloc`: password confirmation for a password account, deletion of the
data and the account, a wrong password deletes nothing, offline keeps the
account; Privacy & data management: the section sits below clearing logs, the
full flow ends on Welcome with the confirmation, and a wrong password keeps
the account with a message).

D5 and D7 executable tests: `test/features/firebase_auth_test.dart` ("the
user is warned only when changes were left unsynced": the offline sign-out
shows `unsyncedChangesMessage` as a warning; an online one shows nothing) and
`test/features/firestore_fresh_start_cleanup_test.dart` (removes exactly the
per-user keys that moved to Firestore for every scope, keeps the AI chat,
auth, device, migration, and unknown keys, keeps the notification permission
without replacing an existing one, and runs once).

"clearing logs" in the same file: a signed-in account clears every meal and
water day in the cloud (not only the 35-day window), offline nothing is
reported as cleared, and without an account the device meals are deleted.

Executable tests: added per phase (fake data sources under `test/`, rules
tests under `test/firestore_rules/`).

## Manual checks

Two devices (or a device and an emulator) signed in to the same account, plus
a second account, for every sync phase; airplane-mode runs for offline cases.

Result: every check below passed on real devices, as reported by the owner
on 2026-12-01, including the later additions (live water, Phase 5 check 7;
meal plan recipe links, Phase 6 check 3; device data after sign-out).
Rules are tested only against the emulator (`demo-` project); deployment is
done by the owner.

Phase 3 (needs the real project; the Firestore data sources are not covered
by unit tests):

1. Device 1, account A: save a recipe in Discover and star a food in Add
   Food. Firebase console → Firestore shows `users/<uid>/savedRecipes/<id>`
   and `users/<uid>/favoriteFoods/<id>`.
2. Device 2, account A: the recipe appears in Saved Recipes without a
   restart; the star shows when Add Food is opened.
3. Device 2, account B: nothing from A is shown.
4. Airplane mode on device 1: save another recipe (shown at once); turn the
   network on: it appears on device 2.
5. Sign out on device 1 right after saving (network on): the save is in the
   console.

Phase 4:

1. Device 1, account A: finish onboarding, then change a goal or allergy in
   Goals & Preferences and a reminder in Notifications. The console shows
   `users/<uid>/preferences/current` with `onboarding` and `settings`
   sections and no `pushPermissionStatus`.
2. Device 2 (fresh install or cleared data), account A, online: Splash opens
   Home directly; goals, allergies, targets, and reminders match device 1.
3. Device 2 again with cleared data, airplane mode on, sign-in restored:
   Splash shows "We couldn't load your profile" and "Try again" instead of
   onboarding; turn the network on and tap "Try again": Home opens and the
   console still shows A's profile unchanged.
4. Account B on device 2: B's own profile only.

Phase 5:

1. Device 1, account A: log a meal and add 250 ml of water. The console
   shows `users/<uid>/mealLogs/<mealId>` (with `createdAt`, `loggedAt` as a
   timestamp) and `users/<uid>/waterDays/<today>` with `consumedMl: 250` and
   the day's goal.
2. Device 2, account A: the meal appears in the diary without a restart;
   the water total shows when the Water screen is opened.
3. Add 250 ml on both devices at about the same time: the day ends at 750
   ml (increments add up).
4. Airplane mode on device 1: log a meal and add water (both shown at once);
   turn the network on: both reach the console and device 2.
5. Edit and delete a meal: the console follows; `createdAt` does not change.
6. Account B: none of A's meals or water.
7. Live water: keep the Water screen open on device 2 (account A) and add
   250 ml on device 1: device 2 shows the new total within seconds without
   reopening the screen, and so does Home. Adding on device 2 itself shows
   at once with no flicker.

Phase 6:

1. Device 1, account A: approve an AI plan or add a recipe to today's plan.
   The console shows `users/<uid>/mealPlans/<yyyy-MM-dd>`.
2. Device 2, account A: the plan appears; account B does not see it.
3. Generate an AI plan and open each meal in Edit Meal Plan: a meal either
   opens an existing recipe or is not tappable; none opens a missing
   recipe.

Phase 7 (after deploying the rules):

1. Account A (email): Profile → Privacy & data management → "Delete
   account" → tick the box → "Delete account" → enter the password. The app
   opens Welcome with "Your account and all of its data were deleted."; the
   console shows no `users/<uid>` and Authentication no longer lists A.
2. A Google account: the same, choosing the Google account again instead of
   a password.
3. A wrong password, or airplane mode: the account stays, with an error
   message.
4. Sign out in airplane mode after a change: a warning says the change will
   sync at the next sign-in on this device.

Device data after sign-out (owner decision, 2026-12-01):

1. Android backups are off: `adb shell bmgr backupnow
   com.example.nutrivision_capstone_project` reports the package as not eligible for backup, and Settings → System →
   Backup → App data does not list NutriVision. Covered manually only; the
   manifest has no Flutter test.
2. Account A chats with the AI assistant, signs out, and B signs in: B's
   chat is empty. A signs in again: A's chat is back.
