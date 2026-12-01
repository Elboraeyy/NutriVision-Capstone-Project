# Goals & Dietary Preferences Test Plan

## Scope

Presentation alignment of `GoalsPreferencesScreen` (route
`profile-preferences`) with Figma frame `206:5938` "Goals & Dietary
Preferences" (see `docs/figma/profile/goals-dietary-preferences/design-notes.md`).
Routes, `OnboardingBloc`, domain, data and dependencies are unchanged.

Changes:

- Header: the shared `MealFlowHeader` ("← Profile & Settings", two-line
  "Goals & dietary preferences.", subtitle); the green band continues behind
  the first card (as in Figma). `GoalsDietaryHeader` was removed.
- `goals_preferences_widgets.dart` cards restyled (names and APIs kept):
  `YourGoalCard` (surface green, dark target circle, goal, summary, pencil;
  "Body metrics" kept), `AllergiesCard` (soft green, dark ✓ chips, note,
  "Edit allergies ›"), `YourDailyTargetsCard` (pills: Calories cream, Protein
  and Water soft green, Carbohydrates yellow, Fat peach; "Reset auto" when
  custom), `DietaryPatternCard`, `FoodPreferencesCard` (44 px pencil
  buttons). The edit dialogs are unchanged.
- Save is the shared `AppActionButton` (lime ✓), with an outline Cancel and
  the footer "Current saved settings · Save only after editing" / "Unsaved
  edits · Save to update Home & plans".

Decisions (2026-11-29):

- Saving stays optimistic, as before: `OnboardingBloc` updates the shared
  profile at once and saves in the background; it reports failures but has
  no success signal, and changing it would touch the completed onboarding
  flow. The success toast and return are unchanged.
- "Body metrics" (not in Figma) stays so age/height/weight/activity remain
  editable; the "Reset auto" link appears only after a manual target edit.
- Target validation stays in the edit dialog (range per field, message
  "Enter between … and … <unit>.").

## Verification Cases

1. Header, goal, allergies, the five target pills (labelled with value and
   unit), dietary pattern, food preferences, Save, Cancel and the footer.
2. Editing a target updates its pill, shows "Reset auto" and the unsaved
   footer.
3. An out-of-range target shows the range message.
4. The dietary pattern menu changes the pattern.
5. Cancel reverts edits first, then returns to Profile.
6. Saving updates the profile's custom targets, confirms and returns.
7. No overflow at 320×568, 390×844, 430×932 and text scale 1.0 / 1.3.

## Executable Proof

- [`test/features/goals_preferences_screen_test.dart`](../../../test/features/goals_preferences_screen_test.dart)
  covers cases 1–7.
- [`test/features/full_figma_flow_test.dart`](../../../test/features/full_figma_flow_test.dart)
  saves from this screen inside the Profile suite.
- Visual comparison: local renders in
  `build/visual_review/profile/goals-dietary-preferences/after/`.
