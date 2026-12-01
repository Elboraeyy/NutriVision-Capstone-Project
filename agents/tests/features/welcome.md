# Splash & Welcome Test Plan

## Scope

Presentation alignment of `SplashScreen` (Figma `206:5741`) and
`WelcomeScreen` (Figma `206:5696`); see
`docs/figma/splash/splash/design-notes.md` and
`docs/figma/welcome/welcome/design-notes.md`. Routes, auth/session logic,
domain, data and dependencies are unchanged.

Changes:

- Splash: the logo has the semantic label "NutriVision". Layout already
  matched Figma.
- Welcome: header 141 + status bar (radius 60, title 25, subtitle 11.5) via
  new optional `AppGreenHeader` parameters (alignment, padding, sizes, gaps;
  defaults unchanged). Figma spacing for the illustration, tagline, body
  (13.5), tiles (68, radius 16) and pills (52, circle 36). The footer stays
  above the bottom safe area.
- Accessibility: Welcome pills are buttons; at large text the body and tile
  labels wrap (they were truncated/clipped), tiles share one height, and a
  minimum gap separates tiles and actions.

## Verification Cases

1. Splash shows the labelled logo, then opens Welcome on a cold start.
2. Welcome shows every Figma text: header, tagline, body, the three tiles,
   Sign Up, Sign In and the footer.
3. Sign Up / Sign In are buttons and call their callbacks (the router pushes
   `sign-up` / `sign-in`).
4. The footer ends above the bottom safe area.
5. Tile labels have no line limit at text scale 1.3.
6. No overflow at 320×568, 390×844, 430×932 and text scale 1.0 / 1.3.

## Executable Proof

- [`test/widget_test.dart`](../../../test/widget_test.dart) covers case 1.
- [`test/features/welcome_screen_test.dart`](../../../test/features/welcome_screen_test.dart)
  covers cases 2–6.
- [`test/features/full_figma_flow_test.dart`](../../../test/features/full_figma_flow_test.dart)
  covers the cold-boot Splash → Welcome route.
- Visual comparison: local renders in `build/visual_review/splash/splash/after/`
  and `build/visual_review/welcome/welcome/after/`.
