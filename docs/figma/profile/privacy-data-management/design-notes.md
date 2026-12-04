# Privacy & Data Management — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:5750
Frame: Privacy & Data Management (390×1142)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Privacy & Data Management.png" (780×2284); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `profile/presentation/screens/privacy_data_screen.dart`

## Layout (Observed; sizes Estimated)
Header "← Profile & Settings", **"Privacy & data management."**, "Understand your data and your options." Cards: "View your data" ("Open food diary" row ›); "Privacy & AI data" (softGreen; "Allow meal photo processing" switch on; "How photos are used"; "Review AI estimates"); "Manage account data" ("Request data export" ›; "Delete account & data" red title; nested peach "Confirm deletion" box with checkbox "I understand this is permanent and irreversible", outline "Cancel" and "Delete" buttons). Bottom nav (Profile).

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #F4E5DE ≈ peach | confirm-deletion box | `AppColors.peach` (Estimated, lighter tint) |

All other colours on this frame match the palette summary in
[`../../app/ui-design-all-screens/design-notes.md`](../../app/ui-design-all-screens/design-notes.md#7-manual-export-palette).

## Typography (Estimated, PlusJakartaSans via the theme)

| Role | Size / weight (390 ref) | Wrap in |
| --- | --- | --- |
| Back / context label | 14 Bold, cream | `AppResponsive.font(context, 14)` |
| Header title | 30 ExtraBold, cream | `AppResponsive.font(context, 30)` |
| Header subtitle | 14 Regular, cream ~80% | `AppResponsive.font(context, 14)` |

## Assets

None.

## States, interactions and feedback

Delete disabled until checkbox ticked (Inferred); export request → `AppToast.info` (unavailable without backend).

## Accessibility

Switch semantics; destructive action labelled.

## Open questions

None.
