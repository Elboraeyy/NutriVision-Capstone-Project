# Water Tracker Test Plan

## Scope

Presentation alignment of `WaterTrackerScreen` with Figma frame `206:8344`
(see `docs/figma/water_tracker/water-tracker/design-notes.md`). Domain, data,
`WaterBloc`, routing, and Home synchronization are unchanged.

## Verification Cases

1. The screen renders the header, floating summary card, quick add tiles,
   custom amount card, and "Add water" action.
2. Quick add dispatches `WaterAdded`, updates the visible amount, and shows no
   toast (the change is already visible).
3. A valid custom amount dispatches `WaterAdded` and shows a success toast.
4. An empty or zero custom amount shows a warning toast and adds nothing.
5. No overflow at 320×568 (text scale 1.0 and 1.3), 390×844 and 430×932 at
   text scale 1.3. The header and summary card clamp text scaling at 1.15.
6. The floating navigation is hidden while the keyboard is open, so it never
   covers the custom amount input.
7. A repository failure still shows an error toast through the `BlocConsumer`
   listener.
8. Accessibility: the back action, avatar, quick add tiles (with selected
   state), and "Add water" expose button semantics; the summary card reads as
   one label.

## Executable Proof

- [`test/features/water_tracker_test.dart`](../../../test/features/water_tracker_test.dart)
  covers cases 1–6, plus data source and Bloc behavior.
- Case 7 relies on the existing listener; case 8 and visual fidelity are
  checked in the review and visual comparison.
