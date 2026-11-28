# Stage 03 Test: UI and Design System

## Visual checklist

- [ ] Existing colors, typography, spacing, and responsive helpers are reused.
- [ ] Feature-specific widgets are in the feature folder.
- [ ] Shared widgets are used before creating duplicates.
- [ ] Overlay headers and floating navigation preserve transparent space.
- [ ] Narrow, normal, and wide layouts do not clip or overflow.
- [ ] Long text, loading, empty, and failure states are readable.

## Accessibility checklist

- [ ] Important controls have meaningful labels.
- [ ] Tap targets are reasonable.
- [ ] Contrast remains readable.
- [ ] Meaning does not depend on color alone.
- [ ] Keyboard/focus/text scaling concerns are considered.

## Executable proof

- [ ] Widget test renders the initial state.
- [ ] Widget test covers the main interaction.
- [ ] Widget test covers loading/error/empty state when applicable.
- [ ] Route/navigation behavior is tested when changed.

## Figma fidelity checklist

Apply when the screen is implemented from a Figma design (see
[`../../skills/visual-testing.md`](../../skills/visual-testing.md)):

- [ ] Design notes exist in `docs/figma/<feature>/<frame>/` and are approved.
- [ ] Every color is the `AppColors` token recorded in the design notes.
- [ ] Spacing and sizes are within ±2 logical px at 390×844.
- [ ] Font sizes and weights match the typography table.
- [ ] Every state listed in the design notes renders correctly.
- [ ] Required assets are registered through `AppAssets`.
- [ ] Renders at 320×568, 390×844, and 430×932 (text scale 1.0 and 1.3) were
      compared locally under `build/visual_review/` and differences reported.
