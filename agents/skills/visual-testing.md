# Skill: Visual Testing and Figma Comparison

## Use this skill when

A screen has been implemented or changed from a design reference, or the owner
asks whether the implementation matches Figma.

## Rules

- Visual renders are local review artifacts. Write them under the ignored
  `build/visual_review/` directory. Do not commit them and do not add visual
  snapshot tests to CI; rendering differs between Windows, macOS, and Linux.
- Compare against the cached reference in `docs/figma/<feature>/<frame>/`
  instead of fetching the design again.
- Use only existing tooling: `flutter_test` (rendering, `matchesGoldenFile`,
  `tester.view` sizing), a running app with hot reload, and the widget
  inspector. Do not add packages for visual testing.
- Load the real `PlusJakartaSans` font in render scripts so text metrics are
  comparable; the default test font is not.
- Render at these logical sizes: 320×568 (small), 390×844 (reference), and
  430×932 (large), with text scale 1.0 and 1.3.

## Comparison checklist

- Layout structure and section order match the frame.
- Spacing and sizes are within ±2 logical pixels at the 390×844 reference.
- Colors are the exact `AppColors` tokens recorded in the design notes.
- Font sizes and weights match the typography table.
- Corner radii, shadows, and overlay/transparent areas match.
- Icons and assets are the approved ones and are crisp.
- Every state listed in the design notes renders correctly.
- No overflow, clipping, or `RenderFlex` errors at any tested size.

## Workflow

1. Read the design notes and `reference.png` for the frame.
2. Render the screen at the required sizes into `build/visual_review/`.
3. Compare each render with the reference, section by section.
4. Report each difference with location, expected value, actual value, and
   whether it is intentional (for example a responsive adaptation).
5. Fix unintended differences through the normal implementation workflow and
   re-render.

## Common mistakes

- Committing generated render images or adding them to CI.
- Comparing at a device size different from the Figma frame without converting.
- Ignoring large text scale and small screens.
- Re-fetching the Figma screenshot instead of using the cache.
