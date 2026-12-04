---
name: nv-visual-compare
description: NutriVision visual testing and Figma comparison. Renders implemented screens locally into build/visual_review/ at the standard phone sizes and text scales and compares them with the cached Figma reference in docs/figma/, reporting measurable differences.
when_to_use: Use after a NutriVision screen is implemented or changed from a design, or when the user asks whether a screen matches Figma, looks right on small or large phones, or handles large text.
---

# NutriVision visual comparison

Rules: [visual-testing.md](../../../agents/skills/visual-testing.md),
[stage 03 UI checklist](../../../agents/tests/stages/03-ui-test.md), and
[figma-design-implementation.md](../../../agents/skills/figma-design-implementation.md).

## Steps

1. Read `docs/figma/<feature>/<frame>/design-notes.md` and view `reference.png`
   with the Read tool. Do **not** call Figma; if the reference is missing, ask
   the user before using `nv-figma-to-flutter`.
2. Render the screen with a temporary `flutter_test` script kept outside `test/`
   (for example in the session scratchpad), using the app's real providers or
   in-memory repositories, the `PlusJakartaSans` font loaded with `FontLoader`,
   and `tester.view.physicalSize` / `devicePixelRatio` for each size:
   320×568, 390×844, 430×932 at text scale 1.0 and 1.3. Write PNGs to
   `build/visual_review/<feature>/<frame>/`.
3. View each render with Read and compare it with `reference.png` using the
   checklist in the shared guide.
4. With a running app, use Dart MCP `widget_inspector` to confirm exact sizes,
   paddings, and colors of differing widgets, and `get_runtime_errors` for
   overflow errors.
5. Report differences as: location · expected · actual · intentional? · fix.

## Never

- Commit renders, add golden files to `test/`, or add visual tests to CI.
- Add packages (no `flutter_driver`, `golden_toolkit`, or similar);
  `flutter_driver_command` stays unused.
- Weaken tests or tolerances to make a comparison pass.
