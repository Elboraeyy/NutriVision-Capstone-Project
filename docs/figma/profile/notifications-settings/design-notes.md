# Notifications Settings — design notes

```text
Figma file key: dEEUDD8LRXORixaknFbKe2
Node ID: 206:5840
Frame: Notifications Settings (390×1159)
Fetched: 2026-11-29
Status: implemented
Source: manual 2x PNG export "figma-exports/Notifications Settings.png" (780×2318); no Figma MCP data
```

Labels: **Observed** = visible in `reference.png` or sampled from its pixels.
**Estimated** = measured by eye from the 2x export and converted to the 390
reference; check it during the visual comparison. There is no Figma layer data
for this frame, so exact font sizes, radii, shadows and spacing are estimates.

Code target: `profile/presentation/screens/notifications_settings_screen.dart`

## Layout (Observed; sizes Estimated)
Header (≈ 201): "← Profile & Settings", **"Notifications settings."** (2 lines), "A routine that works for you." **Figma defect:** the bottom navigation is drawn directly under the header (y ≈ 210) — ignore it. Cards: "Device permission" (surfaceGreen) with text and "Push notifications" + "Choose ⌄" pill; "Meal logging reminders" (softGreen, fork icon, "No saved schedule", "Meal reminders" Choose); "Water reminders" (softGreen, drop icon); "Sound & quiet hours" (Reminder sound Choose, Quiet hours "Not set"). Note "Schedules and preferences are editable drafts…"; primary pill "Save changes" (no icon); "Draft only · No changes saved yet".

## Token mapping (Observed by pixel sampling)

| Figma colour | Use | NutriVision token |
| --- | --- | --- |
| #E1E8D6 | reminder cards | `AppColors.softGreen` |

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

Save success/failure → `AppToast`.

## Accessibility

Dropdown pills labelled with their setting.

## Open questions

Should this pushed screen show the bottom navigation at the bottom (like Goals / Privacy) or none?
