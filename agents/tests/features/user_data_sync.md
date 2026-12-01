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
| 1 Local isolation and race fixes | Partly done: meals, saved recipes, profile settings, onboarding, water. AI chat and meal plans wait until the owner's local changes in those repositories are committed. Favorite foods already capture the scope per operation. |
| 2 Rules and emulator tests | Done (emulator only); the owner deploys `firestore.rules` before Phase 3 ships |
| 3 Saved recipes, favorite foods | Planned |
| 4 Unified preferences, onboarding | Planned |
| 5 Meal logs, water | Planned |
| 6 Meal plans | Planned |
| 7 Account deletion, export, cleanup | Planned |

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

Executable tests: added per phase (fake data sources under `test/`, rules
tests under `test/firestore_rules/`).

## Manual checks

Two devices (or a device and an emulator) signed in to the same account, plus
a second account, for every sync phase; airplane-mode runs for offline cases.
Rules are tested only against the emulator (`demo-` project); deployment is
done by the owner.
