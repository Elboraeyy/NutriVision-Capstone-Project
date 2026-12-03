# Onboarding Feature Test Plan

## Acceptance matrix

- [ ] Goal selection updates the shared onboarding draft.
- [ ] Dietary preferences, favorite foods, and allergies remain in one draft.
- [ ] Draft saving reports loading, success, and failure correctly.
- [ ] Reset returns the draft to its initial state.
- [ ] Completion validates required information and persists the result.
- [ ] Back/next navigation does not create duplicate local state.
- [ ] Completion failure keeps the user on a recoverable screen.

## Required executable coverage

- [x] Existing onboarding state test: `test/features/onboarding_cubit_test.dart`.
- [ ] Bloc event tests for every draft mutation.
- [ ] Save/complete use case tests.
- [ ] Widget tests for all step validation and navigation.
- [ ] Integration test for account creation through onboarding completion.

## Figma alignment: Your Goal, Food Preferences, Allergies (2026-11-29)

Scope: presentation of `GoalScreen` (`206:5513`), `FoodPreferencesScreen`
(`206:5440`) and `AllergiesScreen` (`206:5372`); see the design notes under
`docs/figma/onboarding/`. `OnboardingBloc`, events, routes and the 5-step
flow are unchanged. The shared `OnboardingScaffold` / `OnboardingHeader` /
`OnboardingContent` also restyle the non-Figma steps Your profile and Daily
targets.

Changes:

- Header on `AppGreenHeader`: back row, "STEP n OF 5" + progress bar
  (`eyebrowTrailing`), left-aligned title and subtitle, 192 + status bar.
  Figma's "OF 3" label is not used; its 5-segment bar matches the app flow.
- Goal cards 76 high with rounded-square tiles, Figma selected state, button
  and selected semantics; sprout asset for "Eat healthier".
- Chips 35 high, `surfaceGreen` / `borderGreen`, selected semantics;
  "Add custom food" as a chip; skip link as a 44 pt button.
- Allergies: "None" row with its helper; safety card without hard line
  breaks.
- Body bottom stays above the home indicator.

Verification cases:

1. Header: step label and bar sit between Back and the title, left-aligned;
   the bar is announced as "Step 1 of 5".
2. Tapping a goal card selects it (shared Bloc state) and announces it.
3. Chips announce selection; "Add custom food" is present; the skip link is
   ≥ 44 pt.
4. "None" sits beside its helper; choosing it clears picked allergens.
5. The safety notice text has no hard line breaks.
6. No overflow for all five onboarding routes at 320×568, 390×844, 430×932
   and text scale 1.0 / 1.3.
7. The full 5-step flow still reaches Home.

Executable proof:

- [`test/features/onboarding_screens_test.dart`](../../../test/features/onboarding_screens_test.dart)
  covers cases 1–6.
- [`test/features/full_figma_flow_test.dart`](../../../test/features/full_figma_flow_test.dart)
  covers case 7 (it now pumps a frame after scrolling to "Save & go to Home",
  which sits lower under the taller header).
- [`test/features/onboarding_cubit_test.dart`](../../../test/features/onboarding_cubit_test.dart)
  covers the Bloc state.
- Visual comparison: `build/visual_review/onboarding/<frame>/after/` (before:
  `…/before/`; selected states: `…/selected/`).

## Add an allergy that is not listed (owner request, 2026-12-03)

The Allergies step has an "Add allergy" chip below the listed allergens. It
asks for a name (required, at most 40 characters), then selects it:

- A name for a listed allergen, or one of its synonyms ("dairy", "gluten"),
  selects the listed chip instead of adding a duplicate.
- An added allergy shows as a selected chip; tapping it removes it. Adding one
  clears None. It is never sent to the AI.
- Safety: an allergy the user added is matched by name
  (`Allergens.mentioned`): recipes whose title or ingredients mention it are
  not planned or suggested (`Recipe.isSafeFor`), and the meal review and Add
  food warn for foods whose name mentions it (`Allergens.matchingIn`). This
  also covers allergies added in Goals & Preferences. The match is broad (part
  of a word counts; "Strawberries" also finds "strawberry") but it cannot know
  other names for the same food ("Dijon" alone is missed).

Executable tests: `test/features/onboarding_screens_test.dart` (added and
selected, None cleared, removed again; a listed allergen selects its chip; an
empty name is refused; all failed first: no Add allergy chip) and
`test/features/allergens_test.dart` (a recipe naming an added allergy is not
safe, plural to singular, and `matchingIn`; failed first).
