# Analyzing Meal — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:7773
Frame: Analyzing Meal (390×844)
Fetched: 2026-11-29
Status: implemented
```

## Structure (Figma, 390 reference)

- **Flow header:** same as Camera Scanner; title "A closer look", subtitle
  "Getting to know your meal." Figma's back label here is 14 Bold, gap 8,
  versus 13 ExtraBold, gap 10 on Camera Scanner (Inferred accidental); the
  shared `AppFlowHeader` is used for both.
- **Content** (padding 20, gap 24):
  - Meal photo, 260 high, radius 30.
  - **Analysis status card:** `surfaceGreen`, radius 30, padding 20, gap 16.
    32 spinner + "Analyzing your photo…" 18 ExtraBold darkGreen (gap 12),
    then body 14 mutedGreen, line 1.55.
  - **Cancel analysis:** 52 high outline pill (borderGreen, cream fill),
    14 SemiBold green; "Nothing has been added to your diary." 12 mutedGreen,
    centred (gap 12).

## Decisions

| Item | Decision | Class |
| --- | --- | --- |
| "Continue to review" | Kept above Cancel, styled as a 52 green pill. Figma only shows the in-progress state. Since the Gemini analysis works, the review opens by itself when the estimate is ready (owner request, 2026-12-03), replacing this screen so Back returns to the scanner; the button stays as a fallback | Owner decision |
| "AI VISION" chip, photo shadow | Removed; not in Figma | Confirmed |
| Back action | Still cancels: clears the draft, then goes back | Confirmed, existing behaviour |
| Status text | "…" character, as in Figma; the existing test was updated | Confirmed |
| Accessibility | Status card is a live region; photo has a semantic label | Proposed |

## Manual export

`export@2x.png` is a copy of the owner's 2x PNG export from `figma-exports/` (added 2026-11-29). `reference.png` (Figma MCP screenshot) stays the comparison reference; use the export for finer detail.
