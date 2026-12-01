# Camera Scanner — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:7802
Frame: Camera Scanner (390×844)
Fetched: 2026-11-29
Status: implemented
```

`reference.png` is the screenshot returned with `get_design_context`.

## Structure (Figma, 390 reference)

- **Flow header:** green, bottom radius 48, padding 20 / bottom 22, left-aligned.
  - Back row 40 high: arrow-left 20, gap 10, label 13 ExtraBold.
  - Title "Scan your meal", 29 ExtraBold, line 1.15.
  - Subtitle "A quick photo. A clearer food diary.", 13 softGreen, line 1.4.
- **Content** (padding 20, gap 16):
  - **Viewfinder:** 350 high, radius 30; meal photo; white framing corners
    inset 24; flash control 44 (green circle, zap-off, top-right); zoom "1×"
    44 (green circle, bottom centre).
  - **Guidance:** "Keep the whole meal in view" 16 ExtraBold darkGreen;
    "Good light helps us estimate portions." 13 mutedGreen, line 1.5.
  - **Capture controls** (gap 24): two 104 columns.
    - Choose photo: 48 softGreen tile, radius 16, images icon 24, label 12 Bold green.
    - Take photo: shutter 76 with 3 px green ring and 60 green circle, camera
      icon 26, label 12 Bold green.
  - **Footnote:** "You’ll review everything before saving." 12 mutedGreen, centred.

## Decisions

| Item | Decision | Class |
| --- | --- | --- |
| Header | New shared `MealFlowHeader` (meals feature), left-aligned like the already aligned Meal Details header | Confirmed |
| Back label | Figma shows "Home"; kept "Back", because the scanner is also opened from Meal Plan | Proposed |
| "SCANNER" chip and "zoom · AI ready" text | Removed; not in Figma | Confirmed |
| Viewfinder photo | Kept the existing sample image (no camera integration exists), with an icon fallback | Inferred |
| Framing corners | Drawn with a `CustomPainter` instead of bundling the SVG (no `pubspec.yaml` change) | Proposed |
| Flash and zoom toggles | Existing local state behaviour kept; restyled as 44 green circles | Confirmed |
| Text scaling | Header text capped at 1.15; capture labels grow without overflow | Confirmed |
| Capture button states (owner request, 2026-11-29) | Both buttons rest as the 48 softGreen tile (camera icon 24 for Take photo); while pressed each morphs over 150 ms into the shutter (60 green circle, lime icon, 76 ring with 3 px green border). Navigation runs after the morph. Figma has no pressed state | Confirmed |

Local renders: `build/visual_review/meals/camera-scanner/` (ignored by Git).

## Manual export

`export@2x.png` is a copy of the owner's 2x PNG export from `figma-exports/` (added 2026-11-29). `reference.png` (Figma MCP screenshot) stays the comparison reference; use the export for finer detail.
